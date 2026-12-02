import CloudflareKit
import SwiftUI

extension D1TableView {
    func reload() async {
        await firstPage.refresh {
            try await client.d1TableRows(accountId: accountId, databaseId: databaseId, table: table, limit: Self.pageSize)
        }
        if firstPage.error == nil {
            additionalRows = []
            hasReachedEnd = false
            loadMoreError = nil
        }
    }

    func loadMore() async {
        guard !isLoadingMore else { return }
        let offset = rows.count
        isLoadingMore = true
        defer { isLoadingMore = false }
        do {
            let page = try await client.d1TableRows(
                accountId: accountId,
                databaseId: databaseId,
                table: table,
                limit: Self.pageSize,
                offset: offset
            )
            guard rows.count == offset else { return }
            additionalRows.append(contentsOf: page.rows)
            hasReachedEnd = page.rows.count < Self.pageSize
            loadMoreError = nil
        } catch is CancellationError {
        } catch let urlError as URLError where urlError.code == .cancelled {
        } catch {
            loadMoreError = error.localizedDescription
        }
    }
}
