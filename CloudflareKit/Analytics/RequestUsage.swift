public struct RequestUsage: Codable, Sendable {
    public let requests: Int
    public let isMissingPagesFunctions: Bool
}
