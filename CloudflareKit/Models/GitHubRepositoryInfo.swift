import Foundation

public struct GitHubRepositoryInfo: Hashable, Sendable {
    public let ownerId: String
    public let ownerLogin: String
    public let repositoryId: String
    public let repositoryName: String
    public let defaultBranch: String?

    public var fullName: String {
        "\(ownerLogin)/\(repositoryName)"
    }

    public init(
        ownerId: String,
        ownerLogin: String,
        repositoryId: String,
        repositoryName: String,
        defaultBranch: String? = nil
    ) {
        self.ownerId = ownerId
        self.ownerLogin = ownerLogin
        self.repositoryId = repositoryId
        self.repositoryName = repositoryName
        self.defaultBranch = defaultBranch
    }

    public static func parseRepositoryReference(_ rawInput: String) -> (owner: String, name: String)? {
        var trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasSuffix(".git") {
            trimmed = String(trimmed.dropLast(4))
        }
        if let url = URL(string: trimmed), let host = url.host()?.lowercased(),
           host == "github.com" || host == "www.github.com" {
            let components = url.pathComponents.filter { $0 != "/" }
            guard components.count >= 2 else { return nil }
            return (components[0], components[1])
        }
        let components = trimmed.split(separator: "/").map(String.init)
        guard components.count == 2, !components[0].isEmpty, !components[1].isEmpty else {
            return nil
        }
        return (components[0], components[1])
    }
}
