import Foundation

public struct WorkerBuildConfigAutofill: Codable, Hashable, Sendable {
    public let configFile: String?
    public let defaultWorkerName: String?
    public let packageManager: String?
    public let rootDirectory: String?
    public let scripts: [String: String]?
}
