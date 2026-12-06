import Foundation

public struct WorkerBuildRepoConnection: Codable, Hashable, Identifiable, Sendable {
    public let repoConnectionUuid: String
    public let providerType: String
    public let providerAccountId: String
    public let providerAccountName: String
    public let repoId: String
    public let repoName: String
    public let createdOn: Date?
    public let modifiedOn: Date?

    public var id: String { repoConnectionUuid }

    public var fullName: String {
        "\(providerAccountName)/\(repoName)"
    }
}

public struct WorkerBuildRepoConnectionInput: Encodable, Sendable {
    public let providerType: String
    public let providerAccountId: String
    public let providerAccountName: String
    public let repoId: String
    public let repoName: String

    public init(
        providerType: String = "github",
        providerAccountId: String,
        providerAccountName: String,
        repoId: String,
        repoName: String
    ) {
        self.providerType = providerType
        self.providerAccountId = providerAccountId
        self.providerAccountName = providerAccountName
        self.repoId = repoId
        self.repoName = repoName
    }
}
