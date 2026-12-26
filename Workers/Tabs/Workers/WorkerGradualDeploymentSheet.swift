import CloudflareKit
import SwiftUI

struct WorkerGradualDeploymentSheet: View {
    let client: CloudflareClient
    let accountId: String
    let scriptName: String
    let activeDeployment: WorkerDeployment?
    let onDeployed: () async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var versions: CachedResource<[WorkerVersion]>
    @State private var primaryVersionId = ""
    @State private var secondaryVersionId = ""
    @State private var isSplittingTraffic = false
    @State private var primaryPercentage: Double = 90
    @State private var deploymentMessage = ""
    @State private var isDeploying = false
    @State private var errorMessage: String?

    init(
        client: CloudflareClient,
        accountId: String,
        scriptName: String,
        activeDeployment: WorkerDeployment?,
        onDeployed: @escaping () async -> Void
    ) {
        self.client = client
        self.accountId = accountId
        self.scriptName = scriptName
        self.activeDeployment = activeDeployment
        self.onDeployed = onDeployed
        _versions = State(initialValue: CachedResource(key: "worker-versions-\(accountId)-\(scriptName)"))
    }

    private var sortedVersions: [WorkerVersion] {
        (versions.value ?? []).sorted { ($0.number ?? 0) > ($1.number ?? 0) }
    }

    private var secondaryCandidates: [WorkerVersion] {
        sortedVersions.filter { $0.id != primaryVersionId }
    }

    private var canDeploy: Bool {
        guard !isDeploying, !primaryVersionId.isEmpty else { return false }
        if isSplittingTraffic {
            return !secondaryVersionId.isEmpty && secondaryVersionId != primaryVersionId
        }
        return true
    }

    var body: some View {
        NavigationStack {
            Form {
                if sortedVersions.isEmpty && !versions.isLoading {
                    ContentUnavailableView(
                        .workersDeploymentsNoVersions,
                        systemImage: "clock.arrow.circlepath",
                        description: Text(.workersDeploymentsNoVersionsMessage)
                    )
                } else {
                    Section {
                        Picker(.workersDeploymentsPrimaryVersion, selection: $primaryVersionId) {
                            ForEach(sortedVersions) { version in
                                Text(versionLabel(version)).tag(version.id)
                            }
                        }
                        if sortedVersions.count >= 2 {
                            Toggle(.workersDeploymentsSplitTrafficToggle, isOn: $isSplittingTraffic)
                        }
                        if isSplittingTraffic {
                            Picker(.workersDeploymentsSecondaryVersion, selection: $secondaryVersionId) {
                                ForEach(secondaryCandidates) { version in
                                    Text(versionLabel(version)).tag(version.id)
                                }
                            }
                        }
                    }

                    if isSplittingTraffic {
                        Section(.workersDeploymentsTrafficAllocation) {
                            let primaryPercent = Int(primaryPercentage.rounded())
                            let secondaryPercent = 100 - primaryPercent
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(shortVersionLabel(primaryVersionId))
                                    Spacer()
                                    Text("\(primaryPercent)%")
                                        .foregroundStyle(.secondary)
                                }
                                Slider(value: $primaryPercentage, in: 1...99, step: 1)
                                HStack {
                                    Text(shortVersionLabel(secondaryVersionId))
                                    Spacer()
                                    Text("\(secondaryPercent)%")
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }

                    Section {
                        TextField(
                            .workersDeploymentsMessagePlaceholder,
                            text: $deploymentMessage,
                            axis: .vertical
                        )
                        .lineLimit(1...3)
                    } header: {
                        Text(.workersDeploymentsMessage)
                    } footer: {
                        Text(.workersDeploymentConfirmMessage)
                    }

                    if let errorMessage {
                        Section {
                            Text(errorMessage)
                                .foregroundStyle(.red)
                        }
                    }
                }
            }
            .navigationTitle(.workersDeploymentsNewDeployment)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }
                        .disabled(isDeploying)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isDeploying {
                        ProgressView()
                    } else {
                        Button(.workersDeploymentsDeploy) {
                            Task { await deploy() }
                        }
                        .disabled(!canDeploy)
                    }
                }
            }
            .interactiveDismissDisabled(isDeploying)
            .task {
                seedSelection(isUpToDate: false)
                let didRefresh = await versions.refresh {
                    try await client.workerVersions(accountId: accountId, scriptName: scriptName)
                }
                seedSelection(isUpToDate: didRefresh)
            }
            .onChange(of: primaryVersionId) { _, _ in
                if secondaryVersionId == primaryVersionId || secondaryVersionId.isEmpty {
                    secondaryVersionId = secondaryCandidates.first?.id ?? ""
                }
            }
            .onChange(of: isSplittingTraffic) { _, splitting in
                if splitting && (secondaryVersionId.isEmpty || secondaryVersionId == primaryVersionId) {
                    secondaryVersionId = secondaryCandidates.first?.id ?? ""
                }
            }
        }
    }

    private func seedSelection(isUpToDate: Bool) {
        guard !sortedVersions.isEmpty else { return }
        if primaryVersionId.isEmpty {
            if let activeVersions = activeDeployment?.versions, let primary = activeVersions.first,
               sortedVersions.contains(where: { $0.id == primary.versionId }) {
                primaryVersionId = primary.versionId
                if activeVersions.count >= 2 {
                    secondaryVersionId = activeVersions[1].versionId
                    primaryPercentage = max(1, min(99, primary.percentage.rounded()))
                    isSplittingTraffic = true
                }
            } else if isUpToDate {
                primaryVersionId = sortedVersions[0].id
            } else {
                return
            }
        }
        if !sortedVersions.contains(where: { $0.id == primaryVersionId }) {
            primaryVersionId = sortedVersions[0].id
        }
        if secondaryVersionId.isEmpty || secondaryVersionId == primaryVersionId {
            secondaryVersionId = secondaryCandidates.first?.id ?? ""
        }
    }

    private func versionLabel(_ version: WorkerVersion) -> String {
        let shortId = String(version.id.prefix(8))
        if let number = version.number {
            return String(localized: .workersDeploymentsVersionOption(String(number), shortId))
        }
        return shortId
    }

    private func shortVersionLabel(_ versionId: String) -> String {
        if let version = sortedVersions.first(where: { $0.id == versionId }) {
            return versionLabel(version)
        }
        return String(versionId.prefix(8))
    }

    private func deploy() async {
        isDeploying = true
        errorMessage = nil
        defer { isDeploying = false }

        let allocations: [WorkerDeploymentInput.Version]
        if isSplittingTraffic {
            let primaryShare = primaryPercentage.rounded()
            allocations = [
                .init(versionId: primaryVersionId, percentage: primaryShare),
                .init(versionId: secondaryVersionId, percentage: 100 - primaryShare)
            ]
        } else {
            allocations = [.init(versionId: primaryVersionId, percentage: 100)]
        }

        do {
            _ = try await client.deployWorkerVersions(
                accountId: accountId,
                scriptName: scriptName,
                versions: allocations,
                message: deploymentMessage
            )
            DiskCache.shared.remove(for: "worker-deployments-\(accountId)-\(scriptName)")
            await onDeployed()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
