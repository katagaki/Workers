import CloudflareKit
import SwiftUI

struct WorkerDeploymentsView: View {
    let client: CloudflareClient
    let accountId: String
    let scriptName: String
    let scriptTag: String?

    @State private var deployments: CachedResource<[WorkerDeployment]>
    @State private var pendingAction: WorkerDeploymentAction?
    @State private var isShowingGradualDeployment = false

    init(client: CloudflareClient, accountId: String, scriptName: String, scriptTag: String? = nil) {
        self.client = client
        self.accountId = accountId
        self.scriptName = scriptName
        self.scriptTag = scriptTag
        _deployments = State(initialValue: CachedResource(key: "worker-deployments-\(accountId)-\(scriptName)"))
    }

    private var sortedDeployments: [WorkerDeployment] {
        (deployments.value ?? []).sorted { $0.createdOn > $1.createdOn }
    }

    private var activeDeployment: WorkerDeployment? {
        sortedDeployments.first
    }

    private var previousDeployments: [WorkerDeployment] {
        Array(sortedDeployments.dropFirst())
    }

    var body: some View {
        List {
            RefreshErrorSection(resource: deployments)

            Section {
                NavigationLink(value: WorkersDestination.builds(scriptName: scriptName, scriptTag: scriptTag)) {
                    SettingsLabel(title: .workersBuildsTitle, systemImage: "chevron.left.forwardslash.chevron.right", color: .purple)
                }
            }

            if let activeDeployment {
                Section(.workersDeploymentsActive) {
                    DeploymentRow(deployment: activeDeployment, isActive: true)
                    Button {
                        isShowingGradualDeployment = true
                    } label: {
                        Label(.workersDeploymentsSplitTraffic, systemImage: "arrow.triangle.branch")
                    }
                    if activeDeployment.versions.count > 1 {
                        ForEach(activeDeployment.versions, id: \.versionId) { version in
                            Button {
                                pendingAction = WorkerDeploymentAction(versionId: version.versionId)
                            } label: {
                                Label {
                                    Text(.workersDeploymentsPromoteFull)
                                    Text(String(version.versionId.prefix(8)))
                                        .foregroundStyle(.secondary)
                                } icon: {
                                    Image(systemName: "arrow.up.circle")
                                }
                            }
                        }
                    }
                }
            }

            if !previousDeployments.isEmpty {
                Section(.workersDeploymentsHistory) {
                    ForEach(previousDeployments) { deployment in
                        DeploymentRow(deployment: deployment, isActive: false)
                            .swipeActions(edge: .trailing) {
                                if !deployment.versions.isEmpty {
                                    Button(.workersDeploymentsRollbackAction) {
                                        pendingAction = WorkerDeploymentAction(deployment: deployment)
                                    }
                                    .tint(.orange)
                                }
                            }
                            .contextMenu {
                                if !deployment.versions.isEmpty {
                                    Button {
                                        pendingAction = WorkerDeploymentAction(deployment: deployment)
                                    } label: {
                                        Label(.workersDeploymentRollback, systemImage: "arrow.uturn.backward")
                                    }
                                }
                                Button {
                                    UIPasteboard.general.string = deployment.id
                                } label: {
                                    Label(.workersDeploymentsCopyID, systemImage: "doc.on.doc")
                                }
                            }
                    }
                }
            }
        }
        .navigationTitle(.workersDeploymentsTitle)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    isShowingGradualDeployment = true
                } label: {
                    Label(.workersDeploymentsNewDeployment, systemImage: "plus")
                }
            }
        }
        .resourceStatus(deployments, emptyTitle: .workersDeploymentsEmpty, emptySystemImage: "arrow.up.circle")
        .task { await reload() }
        .refreshable { await reload() }
        .sheet(item: $pendingAction) { action in
            WorkerDeploymentConfirmation(
                client: client,
                accountId: accountId,
                scriptName: scriptName,
                action: action,
                onDeployed: reload
            )
        }
        .sheet(isPresented: $isShowingGradualDeployment) {
            WorkerGradualDeploymentSheet(
                client: client,
                accountId: accountId,
                scriptName: scriptName,
                activeDeployment: activeDeployment,
                onDeployed: reload
            )
        }
    }

    private func reload() async {
        await deployments.refresh {
            try await client.workerDeployments(accountId: accountId, scriptName: scriptName)
        }
    }
}
