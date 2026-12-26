import Foundation

public struct WorkerScript: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let tag: String?
    public let createdOn: Date?
    public let modifiedOn: Date?
    public let usageModel: String?
    public let handlers: [String]?
    public let compatibilityDate: String?
    public let compatibilityFlags: [String]?

    public var name: String { id }
}
