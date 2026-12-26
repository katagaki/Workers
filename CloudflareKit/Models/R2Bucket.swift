import Foundation

public struct R2Bucket: Codable, Hashable, Identifiable, Sendable {
    public let name: String
    public let location: String?
    public let storageClass: String?

    public var id: String { name }
}
