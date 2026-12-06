import CloudflareKit
import SwiftUI

struct WorkerBuildTriggerEditorSheet: View {
    let client: CloudflareClient
    let accountId: String
    let scriptName: String
    let trigger: WorkerBuildTrigger
    let onSaved: () async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var triggerName: String
    @State private var branchIncludesText: String
    @State private var branchExcludesText: String
    @State private var buildCommand: String
    @State private var deployCommand: String
    @State private var rootDirectory: String
    @State private var pathIncludesText: String
    @State private var pathExcludesText: String
    @State private var buildCachingEnabled: Bool
    @State private var isSaving = false
    @State private var errorMessage: String?

    init(
        client: CloudflareClient,
        accountId: String,
        scriptName: String,
        trigger: WorkerBuildTrigger,
        onSaved: @escaping () async -> Void
    ) {
        self.client = client
        self.accountId = accountId
        self.scriptName = scriptName
        self.trigger = trigger
        self.onSaved = onSaved
        _triggerName = State(initialValue: trigger.triggerName)
        _branchIncludesText = State(initialValue: trigger.branchIncludes.joined(separator: ", "))
        _branchExcludesText = State(initialValue: trigger.branchExcludes.joined(separator: ", "))
        _buildCommand = State(initialValue: trigger.buildCommand)
        _deployCommand = State(initialValue: trigger.deployCommand)
        _rootDirectory = State(initialValue: trigger.rootDirectory)
        _pathIncludesText = State(initialValue: trigger.pathIncludes.joined(separator: ", "))
        _pathExcludesText = State(initialValue: trigger.pathExcludes.joined(separator: ", "))
        _buildCachingEnabled = State(initialValue: trigger.buildCachingEnabled ?? true)
    }

    private var canSave: Bool {
        !isSaving && !triggerName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                if let connection = trigger.repoConnection {
                    Section(.workersBuildsRepository) {
                        LabeledContent(.workersBuildsRepository, value: connection.fullName)
                    }
                }

                Section {
                    TextField(.workersBuildsTriggerName, text: $triggerName)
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
                }

                Section {
                    TextField(.workersBuildsBranches, text: $branchIncludesText, prompt: Text(.workersBuildsBranchesPlaceholder))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField(.workersBuildsExcludedBranches, text: $branchExcludesText)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField(.workersBuildsPathIncludes, text: $pathIncludesText)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField(.workersBuildsPathExcludes, text: $pathExcludesText)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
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
            .navigationTitle(.workersBuildsEditTrigger)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(.sharedCancel) { dismiss() }
                        .disabled(isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView()
                    } else {
                        Button(.workersBuildsSave) {
                            Task { await save() }
                        }
                        .disabled(!canSave)
                    }
                }
            }
            .interactiveDismissDisabled(isSaving)
        }
    }

    private func parseList(_ text: String) -> [String] {
        text.split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private func save() async {
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }

        let trimmedRoot = rootDirectory.trimmingCharacters(in: .whitespacesAndNewlines)
        let update = WorkerBuildTriggerUpdate(
            triggerName: triggerName.trimmingCharacters(in: .whitespacesAndNewlines),
            buildCommand: buildCommand.trimmingCharacters(in: .whitespacesAndNewlines),
            deployCommand: deployCommand.trimmingCharacters(in: .whitespacesAndNewlines),
            rootDirectory: trimmedRoot.isEmpty ? "/" : trimmedRoot,
            branchIncludes: parseList(branchIncludesText),
            branchExcludes: parseList(branchExcludesText),
            pathIncludes: parseList(pathIncludesText),
            pathExcludes: parseList(pathExcludesText),
            buildCachingEnabled: buildCachingEnabled
        )

        do {
            _ = try await client.updateBuildTrigger(
                accountId: accountId,
                triggerId: trigger.triggerUuid,
                update: update
            )
            DiskCache.shared.remove(for: "worker-builds-\(accountId)-\(scriptName)")
            await onSaved()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
