import CloudflareKit
import SwiftUI

struct GitHubRepoSetupSheet: View {
    let client: CloudflareClient
    let accountId: String
    let scriptName: String
    let scriptTag: String
    let onSaved: () async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var repositoryInput = ""
    @State private var ownerName = ""
    @State private var ownerId = ""
    @State private var repoName = ""
    @State private var repoId = ""
    @State private var isLookingUp = false
    @State private var lookupStatusMessage: String?
    @State private var lookupErrorMessage: String?
    @State private var isManualIDsExpanded = false

    @State private var buildTokens: [WorkerBuildToken] = []
    @State private var isLoadingTokens = false
    @State private var selectedTokenUuid = ""

    @State private var triggerName = String(localized: .workersBuildsTriggerNameDefault)
    @State private var branchesText = "main"
    @State private var buildCommand = ""
    @State private var deployCommand = "npx wrangler deploy"
    @State private var rootDirectory = "/"
    @State private var buildCachingEnabled = true

    @State private var isSaving = false
    @State private var errorMessage: String?

    private var canLookUp: Bool {
        !isLookingUp && GitHubRepositoryInfo.parseRepositoryReference(repositoryInput) != nil
    }

    private var canConnect: Bool {
        !isSaving
            && !ownerName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !ownerId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !repoName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !repoId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !selectedTokenUuid.isEmpty
            && !triggerName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(
                        .workersBuildsRepository,
                        text: $repositoryInput,
                        prompt: Text(.workersBuildsRepositoryPlaceholder)
                    )
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)

                    Button {
                        Task { await lookUpRepository() }
                    } label: {
                        HStack {
                            Text(.workersBuildsLookUpRepository)
                            if isLookingUp {
                                Spacer()
                                ProgressView()
                            }
                        }
                    }
                    .disabled(!canLookUp)

                    if let lookupStatusMessage {
                        Label(lookupStatusMessage, systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    }
                    if let lookupErrorMessage {
                        Text(lookupErrorMessage)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    DisclosureGroup(.workersBuildsManualIDs, isExpanded: $isManualIDsExpanded) {
                        TextField(.workersBuildsOwnerName, text: $ownerName)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        TextField(.workersBuildsOwnerID, text: $ownerId)
                            .keyboardType(.numberPad)
                        TextField(.workersBuildsRepoName, text: $repoName)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        TextField(.workersBuildsRepoID, text: $repoId)
                            .keyboardType(.numberPad)
                    }
                } header: {
                    Text(.workersBuildsRepository)
                } footer: {
                    Text(.workersBuildsGitHubAppFooter)
                }

                Section {
                    Link(destination: WorkerBuildsURLs.githubAppInstallURL) {
                        Label(.workersBuildsInstallGitHubApp, systemImage: "arrow.up.right.square")
                    }
                    Link(destination: WorkerBuildsURLs.dashboardBuildsURL(accountId: accountId, scriptName: scriptName)) {
                        Label(.workersBuildsOpenDashboard, systemImage: "safari")
                    }
                }

                Section(.workersBuildsBuildToken) {
                    if isLoadingTokens {
                        ProgressView()
                    } else if buildTokens.isEmpty {
                        Text(.workersBuildsNoBuildTokens)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else {
                        Picker(.workersBuildsBuildToken, selection: $selectedTokenUuid) {
                            ForEach(buildTokens) { token in
                                Text(token.buildTokenName).tag(token.buildTokenUuid)
                            }
                        }
                    }
                }

                Section {
                    TextField(.workersBuildsTriggerName, text: $triggerName)
                    TextField(.workersBuildsBranches, text: $branchesText, prompt: Text(.workersBuildsBranchesPlaceholder))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField(.workersBuildsBuildCommand, text: $buildCommand, prompt: Text(.workersBuildsBuildCommandPlaceholder))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField(.workersBuildsDeployCommand, text: $deployCommand, prompt: Text(.workersBuildsDeployCommandPlaceholder))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField(.workersBuildsRootDirectory, text: $rootDirectory)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Toggle(.workersBuildsBuildCaching, isOn: $buildCachingEnabled)
                } footer: {
                    Text(.workersBuildsCommaSeparatedFooter)
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle(.workersBuildsConnectGitHub)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }
                        .disabled(isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView()
                    } else {
                        Button(.workersBuildsConnect) {
                            Task { await connectRepository() }
                        }
                        .disabled(!canConnect)
                    }
                }
            }
            .interactiveDismissDisabled(isSaving)
            .task { await loadBuildTokens() }
        }
    }

    private func loadBuildTokens() async {
        isLoadingTokens = true
        defer { isLoadingTokens = false }
        do {
            let tokens = try await client.workerBuildTokens(accountId: accountId)
            buildTokens = tokens
            if selectedTokenUuid.isEmpty, let first = tokens.first {
                selectedTokenUuid = first.buildTokenUuid
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func lookUpRepository() async {
        guard let parsed = GitHubRepositoryInfo.parseRepositoryReference(repositoryInput) else { return }
        isLookingUp = true
        lookupStatusMessage = nil
        lookupErrorMessage = nil
        defer { isLookingUp = false }

        do {
            let info = try await client.resolveGitHubRepository(owner: parsed.owner, name: parsed.name)
            ownerName = info.ownerLogin
            ownerId = info.ownerId
            repoName = info.repositoryName
            repoId = info.repositoryId
            if let defaultBranch = info.defaultBranch, !defaultBranch.isEmpty {
                branchesText = defaultBranch
            }
            lookupStatusMessage = String(localized: .workersBuildsRepositoryFound(info.fullName))

            if let autofill = try? await client.buildConfigAutofill(
                accountId: accountId,
                providerAccountId: info.ownerId,
                repositoryId: info.repositoryId
            ) {
                if let suggestedRoot = autofill.rootDirectory, !suggestedRoot.isEmpty {
                    rootDirectory = suggestedRoot
                }
                if buildCommand.isEmpty, let buildScript = autofill.scripts?["build"], !buildScript.isEmpty {
                    buildCommand = buildScript
                }
                if let deployScript = autofill.scripts?["deploy"], !deployScript.isEmpty {
                    deployCommand = deployScript
                }
            }
        } catch {
            if ownerName.caseInsensitiveCompare(parsed.owner) != .orderedSame
                || repoName.caseInsensitiveCompare(parsed.name) != .orderedSame {
                ownerId = ""
                repoId = ""
            }
            ownerName = parsed.owner
            repoName = parsed.name
            isManualIDsExpanded = true
            lookupErrorMessage = String(localized: .workersBuildsRepositoryNotFound)
        }
    }

    private func connectRepository() async {
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }

        let connectionInput = WorkerBuildRepoConnectionInput(
            providerAccountId: ownerId.trimmingCharacters(in: .whitespacesAndNewlines),
            providerAccountName: ownerName.trimmingCharacters(in: .whitespacesAndNewlines),
            repoId: repoId.trimmingCharacters(in: .whitespacesAndNewlines),
            repoName: repoName.trimmingCharacters(in: .whitespacesAndNewlines)
        )

        let branches = branchesText
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let trimmedRoot = rootDirectory.trimmingCharacters(in: .whitespacesAndNewlines)

        do {
            let connection = try await client.upsertBuildRepoConnection(
                accountId: accountId,
                input: connectionInput
            )
            let triggerInput = WorkerBuildTriggerInput(
                externalScriptId: scriptTag,
                repoConnectionUuid: connection.repoConnectionUuid,
                triggerName: triggerName.trimmingCharacters(in: .whitespacesAndNewlines),
                buildCommand: buildCommand.trimmingCharacters(in: .whitespacesAndNewlines),
                deployCommand: deployCommand.trimmingCharacters(in: .whitespacesAndNewlines),
                rootDirectory: trimmedRoot.isEmpty ? "/" : trimmedRoot,
                branchIncludes: branches.isEmpty ? ["main"] : branches,
                buildCachingEnabled: buildCachingEnabled,
                buildTokenUuid: selectedTokenUuid
            )
            _ = try await client.createBuildTrigger(accountId: accountId, input: triggerInput)
            DiskCache.shared.remove(for: "worker-builds-\(accountId)-\(scriptName)")
            await onSaved()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
