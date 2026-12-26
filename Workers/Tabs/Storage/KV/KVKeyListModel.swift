#if canImport(CloudflareKit)
import CloudflareKit
#endif
import Foundation
import Observation

@MainActor
@Observable
final class KVKeyListModel {
    private let readFirstPage: @MainActor () -> KVKeyPage?
    private let refreshFirstPage: @MainActor (@escaping @MainActor () async throws -> KVKeyPage) async -> Bool
    private let fetchPage: @MainActor (String, String?) async throws -> KVKeyPage
    private let pageQueue = PageOperationQueue()

    private(set) var prefixPage: KVKeyPage?
    private(set) var additionalKeys: [KVKey] = []
    private(set) var nextCursor: String?
    private(set) var activePrefix = ""
    private(set) var isLoadingMore = false
    private(set) var loadError: String?

    private var requestedPrefix = ""
    private var searchSequence = 0

    init(
        firstPage: @escaping @MainActor () -> KVKeyPage?,
        refreshFirstPage: @escaping @MainActor (@escaping @MainActor () async throws -> KVKeyPage) async -> Bool,
        fetchPage: @escaping @MainActor (String, String?) async throws -> KVKeyPage
    ) {
        self.readFirstPage = firstPage
        self.refreshFirstPage = refreshFirstPage
        self.fetchPage = fetchPage
    }

    var keys: [KVKey] {
        let base = activePrefix.isEmpty ? readFirstPage()?.keys ?? [] : prefixPage?.keys ?? []
        return base + additionalKeys
    }

    var hasEmptySearchResults: Bool {
        !activePrefix.isEmpty && loadError == nil && prefixPage?.keys.isEmpty == true
    }

    func reload() async {
        let expectedSequence = searchSequence
        await pageQueue.run { [self] in
            if activePrefix.isEmpty {
                let didRefresh = await refreshFirstPage { [self] in
                    try await fetchPage("", nil)
                }
                guard didRefresh || additionalKeys.isEmpty else { return }
                additionalKeys = []
                nextCursor = readFirstPage()?.nextCursor
                if didRefresh {
                    loadError = nil
                }
            } else {
                guard searchSequence == expectedSequence else { return }
                await performSearch(prefix: activePrefix, sequence: expectedSequence)
            }
        }
    }

    @discardableResult
    func submitSearch(prefix: String) -> Task<Void, Never> {
        let expectedSequence = beginSearch(prefix: prefix)
        return Task { @MainActor in
            await runSearch(prefix: prefix, sequence: expectedSequence)
        }
    }

    @discardableResult
    func handleSearchTextChange(_ searchText: String) -> Task<Void, Never>? {
        guard searchText.isEmpty && (!requestedPrefix.isEmpty || !activePrefix.isEmpty) else {
            return nil
        }
        return submitSearch(prefix: "")
    }

    func search(prefix: String) async {
        let expectedSequence = beginSearch(prefix: prefix)
        await runSearch(prefix: prefix, sequence: expectedSequence)
    }

    func loadMore() async {
        guard !isLoadingMore, nextCursor != nil else { return }
        let targetPrefix = activePrefix
        let expectedSequence = searchSequence
        isLoadingMore = true
        defer { isLoadingMore = false }
        await pageQueue.run { [self] in
            guard activePrefix == targetPrefix, searchSequence == expectedSequence, let cursor = nextCursor else { return }
            loadError = nil
            do {
                let page = try await fetchPage(activePrefix, cursor)
                guard activePrefix == targetPrefix, searchSequence == expectedSequence else { return }
                additionalKeys += page.keys
                nextCursor = page.nextCursor
            } catch is CancellationError {
            } catch let urlError as URLError where urlError.code == .cancelled {
            } catch {
                guard activePrefix == targetPrefix, searchSequence == expectedSequence else { return }
                loadError = error.localizedDescription
            }
        }
    }

    private func beginSearch(prefix: String) -> Int {
        requestedPrefix = prefix
        searchSequence += 1
        return searchSequence
    }

    private func runSearch(prefix: String, sequence: Int) async {
        await pageQueue.run { [self] in
            guard searchSequence == sequence else { return }
            await performSearch(prefix: prefix, sequence: sequence)
        }
        if Task.isCancelled, searchSequence == sequence {
            requestedPrefix = activePrefix
        }
    }

    private func performSearch(prefix: String, sequence: Int) async {
        guard !prefix.isEmpty else {
            guard !activePrefix.isEmpty else { return }
            activePrefix = ""
            prefixPage = nil
            additionalKeys = []
            nextCursor = readFirstPage()?.nextCursor
            loadError = nil
            return
        }
        do {
            let page = try await fetchPage(prefix, nil)
            guard searchSequence == sequence else { return }
            activePrefix = prefix
            prefixPage = page
            additionalKeys = []
            nextCursor = page.nextCursor
            loadError = nil
        } catch is CancellationError {
            if searchSequence == sequence {
                requestedPrefix = activePrefix
            }
        } catch let urlError as URLError where urlError.code == .cancelled {
            if searchSequence == sequence {
                requestedPrefix = activePrefix
            }
        } catch {
            guard searchSequence == sequence else { return }
            if activePrefix == prefix, prefixPage != nil {
                loadError = error.localizedDescription
            } else {
                activePrefix = prefix
                prefixPage = nil
                additionalKeys = []
                nextCursor = nil
                loadError = error.localizedDescription
            }
        }
    }
}
