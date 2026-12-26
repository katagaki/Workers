import Foundation

extension OperationTests {
    @MainActor
    static func testKVKeyList() async throws {
        try await testClearingQueuedSearch()
        try await testClearingInFlightSearchAndRapidResubmission()
        try await testCancelledAndFailedSearchRefresh()
        try await testReloadAndLoadMoreSerialization()
    }

    @MainActor
    private static func testClearingQueuedSearch() async throws {
        let harness = KVKeyListTestHarness()
        harness.pauseNextRequest = true

        let reloadTask = Task { @MainActor in
            await harness.list.reload()
        }
        await harness.waitForPausedRequest()

        let searchTask = harness.list.submitSearch(prefix: "user:")
        let clearTask = harness.list.handleSearchTextChange("")
        precondition(clearTask != nil, "Clearing search text while a search is queued must enqueue a clear")

        harness.resumePausedRequest()
        await reloadTask.value
        await searchTask.value
        await clearTask?.value

        precondition(harness.list.activePrefix.isEmpty, "Cleared search must not leave an active filter")
        precondition(harness.list.keys.map(\.name) == ["-page1"])
        precondition(harness.list.nextCursor == "2")
        precondition(harness.requests == [KVRequest(prefix: "", cursor: nil)], "Outdated queued search must be skipped")

        await harness.list.reload()
        precondition(harness.list.activePrefix.isEmpty)
        precondition(harness.requests == [KVRequest(prefix: "", cursor: nil), KVRequest(prefix: "", cursor: nil)])
    }

    @MainActor
    private static func testClearingInFlightSearchAndRapidResubmission() async throws {
        let harness = KVKeyListTestHarness()
        await harness.list.reload()
        precondition(harness.list.keys.map(\.name) == ["-page1"])

        harness.pauseNextRequest = true
        let inFlightSearch = harness.list.submitSearch(prefix: "user:")
        await harness.waitForPausedRequest()

        let clearTask = harness.list.handleSearchTextChange("")
        precondition(clearTask != nil)
        harness.resumePausedRequest()

        await inFlightSearch.value
        await clearTask?.value
        precondition(harness.list.activePrefix.isEmpty, "Clearing during an in-flight search must discard its result")
        precondition(harness.list.keys.map(\.name) == ["-page1"])
        precondition(harness.list.nextCursor == "2")

        harness.requests = []
        harness.pauseNextRequest = true
        let reloadTask = Task { @MainActor in
            await harness.list.reload()
        }
        await harness.waitForPausedRequest()

        let firstSearch = harness.list.submitSearch(prefix: "first:")
        let secondSearch = harness.list.submitSearch(prefix: "second:")
        harness.resumePausedRequest()

        await reloadTask.value
        await firstSearch.value
        await secondSearch.value
        precondition(harness.list.activePrefix == "second:")
        precondition(harness.list.keys.map(\.name) == ["second:-page1"])
        precondition(harness.requests == [KVRequest(prefix: "", cursor: nil), KVRequest(prefix: "second:", cursor: nil)])
    }

    @MainActor
    private static func testCancelledAndFailedSearchRefresh() async throws {
        let harness = KVKeyListTestHarness()
        await harness.list.search(prefix: "a")
        await harness.list.loadMore()
        await harness.list.loadMore()
        precondition(harness.list.keys.map(\.name) == ["a-page1", "a-page2", "a-page3"])
        precondition(harness.list.nextCursor == "4")

        harness.pauseNextRequest = true
        let cancelledRefresh = Task { @MainActor in
            await harness.list.reload()
        }
        await harness.waitForPausedRequest()
        cancelledRefresh.cancel()
        harness.resumePausedRequest(throwing: CancellationError())
        await cancelledRefresh.value

        precondition(
            harness.list.keys.map(\.name) == ["a-page1", "a-page2", "a-page3"],
            "Cancelling a search refresh must keep previously loaded pages"
        )
        precondition(harness.list.nextCursor == "4")

        await harness.list.loadMore()
        precondition(
            harness.list.keys.map(\.name) == ["a-page1", "a-page2", "a-page3", "a-page4"],
            "Load More after a cancelled refresh must not skip pages"
        )
        precondition(harness.list.nextCursor == "5")

        harness.nextError = URLError(.notConnectedToInternet)
        await harness.list.reload()
        precondition(harness.list.keys.map(\.name) == ["a-page1", "a-page2", "a-page3", "a-page4"])
        precondition(harness.list.nextCursor == "5")
        precondition(harness.list.loadError != nil && !harness.list.hasEmptySearchResults)

        await harness.list.reload()
        precondition(harness.list.keys.map(\.name) == ["a-page1"])
        precondition(harness.list.nextCursor == "2")
        precondition(harness.list.loadError == nil)
    }

    @MainActor
    private static func testReloadAndLoadMoreSerialization() async throws {
        let harness = KVKeyListTestHarness()
        await harness.list.reload()
        precondition(harness.list.nextCursor == "2")

        harness.nextPageCursorOverride = "fresh-2"
        harness.pauseNextRequest = true
        let reloadTask = Task { @MainActor in
            await harness.list.reload()
        }
        await harness.waitForPausedRequest()

        let loadMoreTask = Task { @MainActor in
            await harness.list.loadMore()
        }
        await Task.yield()
        harness.resumePausedRequest()

        await reloadTask.value
        await loadMoreTask.value
        precondition(harness.requests.last == KVRequest(prefix: "", cursor: "fresh-2"))
        precondition(harness.list.keys.map(\.name) == ["-page1", "-pagefresh-2"])
    }
}

private struct KVRequest: Equatable {
    let prefix: String
    let cursor: String?
}

@MainActor
private final class KVKeyListTestHarness {
    var cachedFirstPage: KVKeyPage?
    var requests: [KVRequest] = []
    var pauseNextRequest = false
    var nextError: Error?
    var nextPageCursorOverride: String?
    private var pausedContinuation: CheckedContinuation<Void, Error>?

    lazy var list = KVKeyListModel(
        firstPage: { [unowned self] in
            cachedFirstPage
        },
        refreshFirstPage: { [unowned self] fetch in
            do {
                cachedFirstPage = try await fetch()
                return true
            } catch {
                return false
            }
        },
        fetchPage: { [unowned self] prefix, cursor in
            requests.append(KVRequest(prefix: prefix, cursor: cursor))
            if pauseNextRequest {
                pauseNextRequest = false
                try await withCheckedThrowingContinuation { continuation in
                    pausedContinuation = continuation
                }
            }
            if let error = nextError {
                nextError = nil
                throw error
            }
            let pageLabel = cursor ?? "1"
            let nextCursor: String
            if let override = nextPageCursorOverride, cursor == nil {
                nextPageCursorOverride = nil
                nextCursor = override
            } else if let pageNumber = Int(pageLabel) {
                nextCursor = String(pageNumber + 1)
            } else {
                nextCursor = "\(pageLabel)-next"
            }
            return KVKeyPage(keys: [try makeKey("\(prefix)-page\(pageLabel)")], nextCursor: nextCursor)
        }
    )

    func waitForPausedRequest() async {
        while pausedContinuation == nil {
            await Task.yield()
        }
    }

    func resumePausedRequest(throwing error: Error? = nil) {
        let continuation = pausedContinuation
        pausedContinuation = nil
        if let error {
            continuation?.resume(throwing: error)
        } else {
            continuation?.resume()
        }
    }

    private func makeKey(_ name: String) throws -> KVKey {
        try CloudflareJSON.makeDecoder().decode(KVKey.self, from: Data(#"{"name":"\#(name)"}"#.utf8))
    }
}
