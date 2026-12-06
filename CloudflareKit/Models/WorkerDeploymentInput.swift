import Foundation

public struct WorkerDeploymentInput: Encodable, Sendable {
    public struct Version: Encodable, Sendable {
        public let versionId: String
        public let percentage: Double

        public init(versionId: String, percentage: Double) {
            self.versionId = versionId
            self.percentage = percentage
        }
    }

    public struct Annotations: Encodable, Sendable {
        public let message: String

        enum CodingKeys: String, CodingKey {
            case message = "workers/message"
        }

        public init(message: String) {
            self.message = message
        }
    }

    public let strategy = "percentage"
    public let versions: [Version]
    public let annotations: Annotations?

    public init(versions: [Version], message: String? = nil) {
        self.versions = versions
        let trimmed = message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        self.annotations = trimmed.isEmpty ? nil : Annotations(message: trimmed)
    }
}
