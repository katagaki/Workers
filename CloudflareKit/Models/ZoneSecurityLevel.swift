import Foundation

public struct ZoneSecurityLevel: Decodable, Sendable {
    public let value: String

    public var isUnderAttack: Bool { value == "under_attack" }
}
