import Foundation

public struct WorkerBuildRun: Codable, Hashable, Identifiable, Sendable {
    public struct TriggerMetadata: Codable, Hashable, Sendable {
        public let branch: String?
        public let commitHash: String?
        public let commitMessage: String?
        public let author: String?
        public let buildTriggerSource: String?
    }

    public let buildUuid: String
    public let status: String
    public let buildOutcome: String?
    public let createdOn: Date?
    public let stoppedOn: Date?
    public let buildTriggerMetadata: TriggerMetadata?

    public var id: String { buildUuid }
}

public struct WorkerBuildStartInput: Encodable, Sendable {
    public let branch: String?

    public init(branch: String? = nil) {
        let trimmed = branch?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        self.branch = trimmed.isEmpty ? nil : trimmed
    }
}
