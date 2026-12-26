import CloudflareKit
import SwiftUI

struct KVNamespaceView: View {
    let client: CloudflareClient
    let accountId: String
    let namespaceId: String
    let title: String

    @State private var firstPage: CachedResource<KVKeyPage>
    @State private var list: KVKeyListModel
    @State private var searchText = ""

    init(client: CloudflareClient, accountId: String, namespaceId: String, title: String) {
        self.client = client
        self.accountId = accountId
        self.namespaceId = namespaceId
        self.title = title
        let firstPage = CachedResource<KVKeyPage>(key: "kv-keys-\(accountId)-\(namespaceId)")
        _firstPage = State(initialValue: firstPage)
        _list = State(initialValue: KVKeyListModel(
            firstPage: { firstPage.value },
            refreshFirstPage: { fetch in await firstPage.refresh(fetch) },
            fetchPage: { prefix, cursor in
                try await client.kvKeys(
                    accountId: accountId,
                    namespaceId: namespaceId,
                    prefix: prefix,
                    cursor: cursor
                )
            }
        ))
    }

    var body: some View {
        List {
            RefreshErrorSection(resource: firstPage)
            Section {
                ForEach(list.keys) { key in
                    NavigationLink(value: StorageDestination.kvValue(namespaceId: namespaceId, key: key)) {
                        KVKeyRow(key: key)
                    }
                }
                if list.nextCursor != nil {
                    LoadMoreButton(isLoading: list.isLoadingMore) { await list.loadMore() }
                }
            } footer: {
                if let loadError = list.loadError {
                    Text(loadError)
                }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: Text(.storageKvSearchKeys))
        .onSubmit(of: .search) {
            list.submitSearch(prefix: searchText)
        }
        .onChange(of: searchText) { _, newValue in
            list.handleSearchTextChange(newValue)
        }
        .resourceStatus(firstPage, emptyTitle: .storageKvKeysEmpty, emptySystemImage: "key") { page in
            page.keys.isEmpty && list.activePrefix.isEmpty
        }
        .overlay {
            if list.hasEmptySearchResults {
                ContentUnavailableView.search(text: list.activePrefix)
            }
        }
        // Going back to this list runs the task again, which must not drop the pages already loaded.
        .task {
            if list.additionalKeys.isEmpty {
                await list.reload()
            }
        }
        .refreshable { await list.reload() }
    }
}
