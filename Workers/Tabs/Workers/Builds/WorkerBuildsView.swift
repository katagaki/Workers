import CloudflareKit
import SwiftUI

struct WorkerBuildsView: View {
    let client: CloudflareClient
    let accountId: String
    let scriptName: String
    let initialScriptTag: String?

    @State private var resolvedScriptTag: String?
    @State private var triggers: CachedResource<[WorkerBuildTrigger]>
    @State private var isShowingSetupSheet = false
    @State private var editingTrigger: WorkerBuildTrigger?
    @State private var deletingTrigger: WorkerBuildTrigger?
    @State private var runningTriggerId: String?
    @State private var statusBanner: String?
    @State private var actionError: String?

    init(client: CloudflareClient, accountId: String, scriptName: String, scriptTag: String?) {
        self.client = client
        self.accountId = accountId
        self.scriptName = scriptName
        self.initialScriptTag = scriptTag
        _resolvedScriptTag = State(initialValue: scriptTag)
        _triggers = State(initialValue: CachedResource(key: "worker-builds-\(accountId)-\(scriptName)"))
    }

    private var activeScriptTag: String? {
        resolvedScriptTag ?? initialScriptTag
    }

    private var isPermissionError: Bool {
        if let cloudflareError = triggers.error as? CloudflareError,
           case .http(let statusCode) = cloudflareError {
            return statusCode == 401 || statusCode == 403
        }
        return false
    }

    var body: some View {
        List {
            if isPermissionError {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Label(.workersBuildsPermissionRequired, systemImage: "lock.shield")
                            .font(.headline)
                        Text(.workersBuildsPermissionMessage)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                    Link(destination: TokenTemplate.url) {
                        Label(.workersBuildsUpdateToken, systemImage: "key.fill")
                    }
                }
            } else {
                RefreshErrorSection(resource: triggers)
            }

            if let statusBanner {
                Section {
                    Label(statusBanner, systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
            }

            if let actionError {
                Section {
                    Text(actionError)
                        .foregroundStyle(.red)
                }
            }

            if let loadedTriggers = triggers.value, !loadedTriggers.isEmpty {
                ForEach(loadedTriggers) { trigger in
                    Section {
                        WorkerBuildTriggerRow(trigger: trigger)
                        Button {
                            editingTrigger = trigger
                        } label: {
                            Label(.workersBuildsEditTrigger, systemImage: "slider.horizontal.3")
                        }
                        Button {
                            Task { await runBuild(for: trigger) }
                        } label: {
                            HStack {
                                Label(.workersBuildsRunBuild, systemImage: "play.fill")
                                if runningTriggerId == trigger.triggerUuid {
                                    Spacer()
                                    ProgressView()
                                }
                            }
                        }
                        .disabled(runningTriggerId != nil)
                        Button {
                            Task { await purgeCache(for: trigger) }
                        } label: {
                            Label(.workersBuildsPurgeCache, systemImage: "trash.slash")
                        }
                        .disabled(runningTriggerId != nil)
                        Button(role: .destructive) {
                            deletingTrigger = trigger
                        } label: {
                            Label(.workersBuildsDeleteTrigger, systemImage: "trash")
                        }
                        .disabled(runningTriggerId != nil)
                    }
                }
            } else if !triggers.isLoading && !isPermissionError && triggers.error == nil {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Label(.workersBuildsEmpty, systemImage: "chevron.left.forwardslash.chevron.right")
                            .font(.headline)
                        Text(.workersBuildsEmptyMessage)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)

                    if activeScriptTag != nil {
                        Button {
                            isShowingSetupSheet = true
                        } label: {
                            Label(.workersBuildsConnectGitHub, systemImage: "plus.circle.fill")
                        }
                    } else {
                        Text(.workersBuildsMissingScriptTag)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Section {
                    Link(destination: WorkerBuildsURLs.githubAppInstallURL) {
                        Label(.workersBuildsInstallGitHubApp, systemImage: "arrow.up.right.square")
                    }
                    Link(destination: WorkerBuildsURLs.dashboardBuildsURL(accountId: accountId, scriptName: scriptName)) {
                        Label(.workersBuildsOpenDashboard, systemImage: "safari")
                    }
                }
            }
        }
        .navigationTitle(.workersBuildsTitle)
        .toolbar {
            if activeScriptTag != nil && !isPermissionError {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isShowingSetupSheet = true
                    } label: {
                        Label(.workersBuildsAddTrigger, systemImage: "plus")
                    }
                }
            }
        }
        .task { await reload() }
        .refreshable { await reload() }
        .sheet(isPresented: $isShowingSetupSheet) {
            if let scriptTag = activeScriptTag {
                GitHubRepoSetupSheet(
                    client: client,
                    accountId: accountId,
                    scriptName: scriptName,
                    scriptTag: scriptTag,
                    onSaved: reload
                )
            }
        }
        .sheet(item: $editingTrigger) { trigger in
            WorkerBuildTriggerEditorSheet(
                client: client,
                accountId: accountId,
                scriptName: scriptName,
                trigger: trigger,
                onSaved: reload
            )
        }
        .alert(
            Text(.workersBuildsDeleteTriggerConfirm(deletingTrigger?.triggerName ?? "")),
            isPresented: Binding(
                get: { deletingTrigger != nil },
                set: { if !$0 { deletingTrigger = nil } }
            )
        ) {
            Button(role: .cancel) {}
            Button(.workersBuildsDeleteTrigger, role: .destructive) {
                if let trigger = deletingTrigger {
                    Task { await deleteTrigger(trigger) }
                }
            }
        } message: {
            Text(.workersBuildsDeleteTriggerMessage)
        }
    }

    private func reload() async {
        statusBanner = nil
        actionError = nil
        var tag = activeScriptTag
        if tag == nil {
            if let scripts = try? await client.workerScripts(accountId: accountId),
               let matched = scripts.first(where: { $0.name == scriptName }) {
                tag = matched.tag
                resolvedScriptTag = matched.tag
            }
        }
        guard let scriptTag = tag else { return }
        await triggers.refresh {
            try await client.workerBuildTriggers(accountId: accountId, scriptTag: scriptTag)
        }
    }

    private func runBuild(for trigger: WorkerBuildTrigger) async {
        runningTriggerId = trigger.triggerUuid
        statusBanner = nil
        actionError = nil
        defer { runningTriggerId = nil }
        do {
            _ = try await client.startWorkerBuild(
                accountId: accountId,
                triggerId: trigger.triggerUuid,
                branch: trigger.branchIncludes.first
            )
            statusBanner = String(localized: .workersBuildsBuildQueued)
        } catch {
            actionError = error.localizedDescription
        }
    }

    private func purgeCache(for trigger: WorkerBuildTrigger) async {
        runningTriggerId = trigger.triggerUuid
        statusBanner = nil
        actionError = nil
        defer { runningTriggerId = nil }
        do {
            try await client.purgeWorkerBuildCache(accountId: accountId, triggerId: trigger.triggerUuid)
            statusBanner = String(localized: .workersBuildsCachePurged)
        } catch {
            actionError = error.localizedDescription
        }
    }

    private func deleteTrigger(_ trigger: WorkerBuildTrigger) async {
        runningTriggerId = trigger.triggerUuid
        statusBanner = nil
        actionError = nil
        defer { runningTriggerId = nil }
        do {
            try await client.deleteBuildTrigger(accountId: accountId, triggerId: trigger.triggerUuid)
            DiskCache.shared.remove(for: "worker-builds-\(accountId)-\(scriptName)")
            await reload()
        } catch {
            actionError = error.localizedDescription
        }
    }
}
