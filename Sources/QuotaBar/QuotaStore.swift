import QuotaBarCore

@MainActor
final class QuotaStore {
    var claude = ProviderQuota.empty { didSet { if claude != oldValue { onChange?() } } }
    var codex = ProviderQuota.empty { didSet { if codex != oldValue { onChange?() } } }
    var statusLineInstalled = true { didSet { if statusLineInstalled != oldValue { onChange?() } } }
    var onChange: (() -> Void)?
}
