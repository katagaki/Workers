import Foundation

public struct WorkerBuildTrigger: Codable, Hashable, Identifiable, Sendable {
    public let triggerUuid: String
    public let externalScriptId: String?
    public let triggerName: String
    public let buildCommand: String
    public let deployCommand: String
    public let rootDirectory: String
    public let branchIncludes: [String]
    public let branchExcludes: [String]
    public let pathIncludes: [String]
    public let pathExcludes: [String]
    public let buildCachingEnabled: Bool?
    public let buildTokenUuid: String?
    public let repoConnection: WorkerBuildRepoConnection?
    public let createdOn: Date?
    public let modifiedOn: Date?

    public var id: String { triggerUuid }
}

public struct WorkerBuildTriggerInput: Encodable, Sendable {
    public let externalScriptId: String
    public let repoConnectionUuid: String
    public let triggerName: String
    public let buildCommand: String
    public let deployCommand: String
    public let rootDirectory: String
    public let branchIncludes: [String]
    public let branchExcludes: [String]
    public let pathIncludes: [String]
    public let pathExcludes: [String]
    public let buildCachingEnabled: Bool
    public let buildTokenUuid: String

    public init(
        externalScriptId: String,
        repoConnectionUuid: String,
        triggerName: String,
        buildCommand: String,
        deployCommand: String,
        rootDirectory: String = "/",
        branchIncludes: [String] = ["main"],
        branchExcludes: [String] = [],
        pathIncludes: [String] = ["*"],
        pathExcludes: [String] = [],
        buildCachingEnabled: Bool = true,
        buildTokenUuid: String
    ) {
        self.externalScriptId = externalScriptId
        self.repoConnectionUuid = repoConnectionUuid
        self.triggerName = triggerName
        self.buildCommand = buildCommand
        self.deployCommand = deployCommand
        self.rootDirectory = rootDirectory
        self.branchIncludes = branchIncludes
        self.branchExcludes = branchExcludes
        self.pathIncludes = pathIncludes
        self.pathExcludes = pathExcludes
        self.buildCachingEnabled = buildCachingEnabled
        self.buildTokenUuid = buildTokenUuid
    }
}

public struct WorkerBuildTriggerUpdate: Encodable, Sendable {
    public let triggerName: String?
    public let buildCommand: String?
    public let deployCommand: String?
    public let rootDirectory: String?
    public let branchIncludes: [String]?
    public let branchExcludes: [String]?
    public let pathIncludes: [String]?
    public let pathExcludes: [String]?
    public let buildCachingEnabled: Bool?

    public init(
        triggerName: String? = nil,
        buildCommand: String? = nil,
        deployCommand: String? = nil,
        rootDirectory: String? = nil,
        branchIncludes: [String]? = nil,
        branchExcludes: [String]? = nil,
        pathIncludes: [String]? = nil,
        pathExcludes: [String]? = nil,
        buildCachingEnabled: Bool? = nil
    ) {
        self.triggerName = triggerName
        self.buildCommand = buildCommand
        self.deployCommand = deployCommand
        self.rootDirectory = rootDirectory
        self.branchIncludes = branchIncludes
        self.branchExcludes = branchExcludes
        self.pathIncludes = pathIncludes
        self.pathExcludes = pathExcludes
        self.buildCachingEnabled = buildCachingEnabled
    }
}
