import Foundation

public struct WorkerSettings: Codable, Hashable, Sendable {
    public struct Observability: Codable, Hashable, Sendable {
        public let enabled: Bool
    }

    public let bindings: [WorkerBinding]?
    public let compatibilityDate: String?
    public let compatibilityFlags: [String]?
    public let usageModel: String?
    public let observability: Observability?
}
