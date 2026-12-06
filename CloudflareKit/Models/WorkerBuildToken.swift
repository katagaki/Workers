import Foundation

public struct WorkerBuildToken: Codable, Hashable, Identifiable, Sendable {
    public let buildTokenUuid: String
    public let buildTokenName: String
    public let cloudflareTokenId: String?
    public let createdOn: Date?

    public var id: String { buildTokenUuid }
}
