import Foundation

public struct WorkerBuildRun: Codable, Hashable, Identifiable, Sendable {
    public let buildUuid: String
    public let status: String
    public let createdOn: Date?

    public var id: String { buildUuid }
}

public struct WorkerBuildStartInput: Encodable, Sendable {
    public let branch: String?

    public init(branch: String? = nil) {
        let trimmed = branch?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        self.branch = trimmed.isEmpty ? nil : trimmed
    }
}
