import CloudflareKit
import SwiftUI

struct NamespaceDetailView: View {
    let client: CloudflareClient
    let accountId: String
    let namespace: DurableObjectNamespace

    @State private var range: AnalyticsRange = .day
    @State private var refreshCount = 0
    @State private var firstPage: CachedResource<DurableObjectPage>
    @State private var additionalObjects: [DurableObjectInstance] = []
    @State private var nextCursor: String?
    @State private var isLoadingMore = false
    @State private var loadMoreError: String?
    @State private var pageQueue = PageOperationQueue()

    init(client: CloudflareClient, accountId: String, namespace: DurableObjectNamespace) {
        self.client = client
        self.accountId = accountId
        self.namespace = namespace
        _firstPage = State(initialValue: CachedResource(key: "do-objects-\(accountId)-\(namespace.id)"))
    }

    private var objects: [DurableObjectInstance] {
        (firstPage.value?.objects ?? []) + additionalObjects
    }

    var body: some View {
        List {
            Section {
                AnalyticsRangePicker(range: $range)
                    .listRowSeparator(.hidden)
                NamespaceAnalyticsSummary(client: client, accountId: accountId, namespaceId: namespace.id, range: range, refreshCount: refreshCount)
                    .id(range)
            } header: {
                Text(.tabsAnalytics)
            }

            Section(.sharedOverview) {
                if let className = namespace.className {
                    LabeledContent(.durableObjectsClass, value: className)
                }
                if let script = namespace.script {
                    LabeledContent(.durableObjectsWorker, value: script)
                }
                LabeledContent(.durableObjectsStorage, value: namespace.storageBackendTitle)
                LabeledContent(.durableObjectsNamespaceID) {
                    Text(namespace.id)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                }
            }

            Section {
                if firstPage.value == nil && firstPage.isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                } else if let error = firstPage.error, firstPage.value == nil {
                    Text(error.localizedDescription)
                        .foregroundStyle(.secondary)
                } else if objects.isEmpty {
                    Text(.durableObjectsObjectsEmpty)
                        .foregroundStyle(.secondary)
                }
                ForEach(objects) { object in
                    DurableObjectRow(object: object)
                }
                if nextCursor != nil {
                    LoadMoreButton(isLoading: isLoadingMore) { await loadMore() }
                }
            } header: {
                Text(.durableObjectsObjectsHeader)
            } footer: {
                if let loadMoreError {
                    Text(loadMoreError)
                } else {
                    Text(.durableObjectsObjectsFooter)
                }
            }
        }
        .navigationTitle(namespace.displayName)
        .navigationBarTitleDisplayMode(.inline)
        // Going back to this list runs the task again, which must not drop the pages already loaded.
        .task {
            if additionalObjects.isEmpty {
                await reload()
            }
        }
        .refreshable {
            refreshCount += 1
            await reload()
        }
    }

    private func reload() async {
        await pageQueue.run {
            let didRefresh = await firstPage.refresh {
                try await client.durableObjects(accountId: accountId, namespaceId: namespace.id)
            }
            guard didRefresh || additionalObjects.isEmpty else { return }
            additionalObjects = []
            nextCursor = firstPage.value?.nextCursor
            if didRefresh {
                loadMoreError = nil
            }
        }
    }

    private func loadMore() async {
        guard !isLoadingMore, nextCursor != nil else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        await pageQueue.run {
            guard let cursor = nextCursor else { return }
            loadMoreError = nil
            do {
                let page = try await client.durableObjects(accountId: accountId, namespaceId: namespace.id, cursor: cursor)
                additionalObjects += page.objects
                nextCursor = page.nextCursor
            } catch is CancellationError {
            } catch let urlError as URLError where urlError.code == .cancelled {
            } catch {
                loadMoreError = error.localizedDescription
            }
        }
    }
}
