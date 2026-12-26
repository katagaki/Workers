import Foundation

public struct WorkerBuildConfigAutofill: Codable, Hashable, Sendable {
    public let rootDirectory: String?
    public let scripts: [String: String]?
}
