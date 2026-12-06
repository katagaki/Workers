import Foundation

public extension CloudflareClient {
    func workerBuildTriggers(accountId: String, scriptTag: String) async throws -> [WorkerBuildTrigger] {
        try await result(path: "accounts/\(accountId)/builds/workers/\(scriptTag)/triggers")
    }

    func workerBuildTokens(accountId: String) async throws -> [WorkerBuildToken] {
        try await result(path: "accounts/\(accountId)/builds/tokens")
    }

    func upsertBuildRepoConnection(
        accountId: String,
        input: WorkerBuildRepoConnectionInput
    ) async throws -> WorkerBuildRepoConnection {
        try await result(
            .put,
            path: "accounts/\(accountId)/builds/repos/connections",
            body: try encode(input)
        )
    }

    func deleteBuildRepoConnection(accountId: String, connectionId: String) async throws {
        let _: APIEnvelope<JSONValue> = try await send(
            .delete,
            path: "accounts/\(accountId)/builds/repos/connections/\(connectionId)"
        )
    }

    func createBuildTrigger(
        accountId: String,
        input: WorkerBuildTriggerInput
    ) async throws -> WorkerBuildTrigger {
        try await result(
            .post,
            path: "accounts/\(accountId)/builds/triggers",
            body: try encode(input)
        )
    }

    func updateBuildTrigger(
        accountId: String,
        triggerId: String,
        update: WorkerBuildTriggerUpdate
    ) async throws -> WorkerBuildTrigger {
        try await result(
            .patch,
            path: "accounts/\(accountId)/builds/triggers/\(triggerId)",
            body: try encode(update)
        )
    }

    func deleteBuildTrigger(accountId: String, triggerId: String) async throws {
        let _: APIEnvelope<JSONValue> = try await send(
            .delete,
            path: "accounts/\(accountId)/builds/triggers/\(triggerId)"
        )
    }

    func startWorkerBuild(
        accountId: String,
        triggerId: String,
        branch: String? = nil
    ) async throws -> WorkerBuildRun {
        try await result(
            .post,
            path: "accounts/\(accountId)/builds/triggers/\(triggerId)/builds",
            body: try encode(WorkerBuildStartInput(branch: branch))
        )
    }

    func purgeWorkerBuildCache(accountId: String, triggerId: String) async throws {
        let _: APIEnvelope<JSONValue> = try await send(
            .post,
            path: "accounts/\(accountId)/builds/triggers/\(triggerId)/purge_build_cache"
        )
    }

    func buildConfigAutofill(
        accountId: String,
        providerType: String = "github",
        providerAccountId: String,
        repositoryId: String,
        rootDirectory: String? = nil
    ) async throws -> WorkerBuildConfigAutofill {
        var query: [URLQueryItem] = []
        if let rootDirectory, !rootDirectory.isEmpty {
            query.append(URLQueryItem(name: "root_directory", value: rootDirectory))
        }
        return try await result(
            path: "accounts/\(accountId)/builds/repos/\(providerType)/\(providerAccountId)/\(repositoryId)/config_autofill",
            query: query
        )
    }

    func resolveGitHubRepository(owner: String, name: String) async throws -> GitHubRepositoryInfo {
        if isDemo {
            let ownerHash = abs(DemoData.stableHash(owner)) % 900_000 + 100_000
            let repoHash = abs(DemoData.stableHash("\(owner)/\(name)")) % 900_000_000 + 100_000_000
            return GitHubRepositoryInfo(
                ownerId: String(ownerHash),
                ownerLogin: owner,
                repositoryId: String(repoHash),
                repositoryName: name,
                defaultBranch: "main"
            )
        }
        var allowed = CharacterSet.urlPathAllowed
        allowed.remove(charactersIn: "/?#%")
        let encodedOwner = owner.addingPercentEncoding(withAllowedCharacters: allowed) ?? owner
        let encodedName = name.addingPercentEncoding(withAllowedCharacters: allowed) ?? name
        guard let url = URL(string: "https://api.github.com/repos/\(encodedOwner)/\(encodedName)") else {
            throw CloudflareError.invalidResponse
        }
        var request = URLRequest(url: url)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw CloudflareError.invalidResponse
        }
        guard (200..<300).contains(httpResponse.statusCode) else {
            throw CloudflareError.http(statusCode: httpResponse.statusCode)
        }
        let payload = try CloudflareJSON.makeDecoder().decode(GitHubRepositoryPayload.self, from: data)
        return GitHubRepositoryInfo(
            ownerId: String(payload.owner.id),
            ownerLogin: payload.owner.login,
            repositoryId: String(payload.id),
            repositoryName: payload.name,
            defaultBranch: payload.defaultBranch
        )
    }
}

private struct GitHubRepositoryPayload: Decodable {
    struct Owner: Decodable {
        let id: Int64
        let login: String
    }

    let id: Int64
    let name: String
    let defaultBranch: String?
    let owner: Owner
}
