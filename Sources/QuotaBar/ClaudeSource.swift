import Foundation
import QuotaBarCore

/// Observe ~/Library/Application Support/QuotaBar/claude.json, écrit par le script de status line.
@MainActor
final class ClaudeSource {
    private let store: QuotaStore
    private var source: DispatchSourceFileSystemObject?
    private var lastModification: Date?

    init(store: QuotaStore) {
        self.store = store
    }

    func start() {
        try? FileManager.default.createDirectory(at: Paths.supportDir, withIntermediateDirectories: true)
        reload()
        let fd = open(Paths.supportDir.path, O_EVTONLY)
        guard fd >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: .write, queue: .main)
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated { self?.reload() }
        }
        source.setCancelHandler { close(fd) }
        source.resume()
        self.source = source
    }

    func reload() {
        let url = Paths.claudeSnapshot
        let modified = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
        guard let modified, let data = try? Data(contentsOf: url) else {
            if store.claude.updatedAt == nil {
                store.claude = ProviderQuota(error: "En attente d’une réponse de Claude Code")
            }
            return
        }
        guard modified != lastModification else { return }
        lastModification = modified
        let transcriptModified = ClaudeSnapshotParser.transcriptPath(data).flatMap {
            (try? FileManager.default.attributesOfItem(atPath: $0))?[.modificationDate] as? Date
        }
        let observed = ClaudeSnapshotParser.observedAt(captureModified: modified, transcriptModified: transcriptModified)
        let incoming = ClaudeSnapshotParser.parse(data, capturedAt: observed)
        store.claude = ClaudeSnapshotMerger.merge(current: store.claude, incoming: incoming)
    }
}
