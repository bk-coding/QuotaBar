import Foundation
import QuotaBarCore

@MainActor
final class QuotaStore {
    var claude = ProviderQuota.empty { didSet { if claude != oldValue { onChange?() } } }
    var codex = ProviderQuota.empty { didSet { if codex != oldValue { onChange?() } } }
    var statusLineInstalled = true { didSet { if statusLineInstalled != oldValue { onChange?() } } }
    /// Dernier réveil du Mac : les chiffres Claude antérieurs sont grisés jusqu'à la prochaine requête.
    var lastWake: Date? { didSet { if lastWake != oldValue { onChange?() } } }
    var claudeAwaiting: Bool { QuotaDisplay.isAwaitingRequest(updatedAt: claude.updatedAt, lastWake: lastWake) }
    var onChange: (() -> Void)?
}
