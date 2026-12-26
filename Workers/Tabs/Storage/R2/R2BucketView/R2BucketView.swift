import CloudflareKit
import SwiftUI

struct R2BucketView: View {
    let client: CloudflareClient
    let accountId: String
    let bucketName: String
    let prefix: String

    @Environment(R2UploadCenter.self) var uploads

    @State var firstPage: CachedResource<R2ObjectPage>
    @State var additionalPages: [R2ObjectPage] = []
    @State var nextCursor: String?
    @State var isLoadingMore = false
    @State var loadMoreError: String?
    @State var pageQueue = PageOperationQueue()

    @State var runner = R2OperationRunner()
    @State var editMode = EditMode.inactive
    @State var selection = Set<String>()
    @State var namePrompt: R2NamePrompt?
    @State var pendingDeletion: [R2Entry]?
    @State var pendingUpload: [URL]?
    @State var pendingOversizedUpload: R2OversizedUpload?
    @State var isImportingFiles = false
    @State var downloads: [R2DownloadedObject] = []

    init(client: CloudflareClient, accountId: String, bucketName: String, prefix: String = "") {
        self.client = client
        self.accountId = accountId
        self.bucketName = bucketName
        self.prefix = prefix
        _firstPage = State(initialValue: CachedResource(key: "r2-objects-\(accountId)-\(bucketName)-\(prefix)"))
    }

    private var title: String {
        guard !prefix.isEmpty else { return bucketName }
        return prefix.split(separator: "/").last.map(String.init) ?? bucketName
    }

    var folders: [String] {
        let firstFolders = firstPage.value?.folders ?? []
        return firstFolders + additionalPages.flatMap(\.folders).filter { !firstFolders.contains($0) }
    }

    // Folders created in the dashboard are zero byte objects whose key is the folder prefix.
    var objects: [R2Object] {
        ((firstPage.value?.objects ?? []) + additionalPages.flatMap(\.objects)).filter { $0.key != prefix }
    }

    var body: some View {
        List(selection: $selection) {
            RefreshErrorSection(resource: firstPage)
            if !folderUploads.isEmpty {
                R2UploadsSection(uploads: folderUploads, client: client)
            }
            if !folders.isEmpty {
                foldersSection
            }
            if !objects.isEmpty || nextCursor != nil {
                objectsSection
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbarContent }
        .environment(\.editMode, $editMode)
        .resourceStatus(firstPage, emptyTitle: .storageR2ObjectsEmpty, emptySystemImage: "folder") { page in
            page.folders.isEmpty && page.objects.allSatisfy { $0.key == prefix } && folderUploads.isEmpty
        }
        .fileImporter(isPresented: $isImportingFiles, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            Task { await prepareUpload(result) }
        }
        .r2NamePrompt($namePrompt)
        .r2FileSaver(downloads: $downloads, runner: runner)
        .modifier(R2BucketConfirmations(
            pendingDeletion: $pendingDeletion,
            pendingUpload: $pendingUpload,
            pendingOversizedUpload: $pendingOversizedUpload,
            delete: { entries in Task { await delete(entries) } },
            upload: { urls in Task { await upload(urls) } },
            continueUpload: { urls in Task { await checkConflicts(urls) } }
        ))
        .r2Operation(runner)
        .task { await reload() }
        .task(id: uploads.completedCount) { await reloadAfterUploads() }
        .refreshable { await reload() }
    }

    // Reloads as many pages as were loaded, and replaces the list only when every page succeeds.
    func reload() async {
        await pageQueue.run {
            let pageCount = additionalPages.count
            var pages: [R2ObjectPage] = []
            var cursor: String?
            let didRefresh = await firstPage.refresh {
                let first = try await client.r2Objects(accountId: accountId, bucketName: bucketName, prefix: prefix)
                cursor = first.nextCursor
                while pages.count < pageCount, let pageCursor = cursor {
                    let page = try await client.r2Objects(
                        accountId: accountId, bucketName: bucketName, prefix: prefix, cursor: pageCursor
                    )
                    pages.append(page)
                    cursor = page.nextCursor
                }
                return first
            }
            if didRefresh {
                additionalPages = pages
                nextCursor = cursor
                loadMoreError = nil
            } else if additionalPages.isEmpty {
                nextCursor = firstPage.value?.nextCursor
            }
        }
    }

    func loadMore() async {
        guard !isLoadingMore, nextCursor != nil else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        await pageQueue.run {
            guard let cursor = nextCursor else { return }
            loadMoreError = nil
            do {
                let page = try await client.r2Objects(accountId: accountId, bucketName: bucketName, prefix: prefix, cursor: cursor)
                additionalPages.append(page)
                nextCursor = page.nextCursor
            } catch is CancellationError {
            } catch let urlError as URLError where urlError.code == .cancelled {
            } catch {
                loadMoreError = error.localizedDescription
            }
        }
    }
}
