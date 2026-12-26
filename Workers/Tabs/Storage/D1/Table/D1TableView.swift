import CloudflareKit
import SwiftUI

struct D1TableView: View {
    let client: CloudflareClient
    let accountId: String
    let databaseId: String
    let table: String

    @State var firstPage: CachedResource<D1QueryResult>
    @State var additionalRows: [[JSONValue]] = []
    @State var hasReachedEnd = false
    @State var isLoadingMore = false
    @State var loadMoreError: String?
    @State var pageQueue = PageOperationQueue()

    static let pageSize = 100

    init(client: CloudflareClient, accountId: String, databaseId: String, table: String) {
        self.client = client
        self.accountId = accountId
        self.databaseId = databaseId
        self.table = table
        _firstPage = State(initialValue: CachedResource(key: "d1-table-\(accountId)-\(databaseId)-\(table)"))
    }

    var columns: [String] {
        firstPage.value?.columns ?? []
    }

    var rows: [[JSONValue]] {
        (firstPage.value?.rows ?? []) + additionalRows
    }

    var canLoadMore: Bool {
        !hasReachedEnd && !rows.isEmpty && rows.count.isMultiple(of: Self.pageSize)
    }

    var body: some View {
        D1ResultTable(columns: columns, rows: rows) {
            if loadMoreError != nil || canLoadMore {
                D1TableLoadMoreFooter(error: loadMoreError, isLoading: isLoadingMore) {
                    await loadMore()
                }
                .task(id: rows.count) {
                    guard loadMoreError == nil else { return }
                    await loadMore()
                }
            }
        }
        .safeAreaBar(edge: .top, spacing: 0) {
            if firstPage.error != nil, firstPage.value != nil {
                RefreshErrorSection(resource: firstPage)
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .navigationTitle(table)
        .navigationBarTitleDisplayMode(.inline)
        .resourceStatus(firstPage, emptyTitle: .storageD1NoRows, emptySystemImage: "tablecells") { $0.rows.isEmpty }
        .task { await reload() }
        .refreshable { await reload() }
    }
}
