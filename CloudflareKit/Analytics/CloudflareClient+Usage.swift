import Foundation

public extension CloudflareClient {
    func requestUsage(accountId: String, since start: Date, until end: Date = .now) async throws -> RequestUsage {
        async let workers = requestTotal(accountId: accountId, dataset: "workersInvocationsAdaptive", start: start, end: end)
        async let pagesFunctions = pagesFunctionsTotal(accountId: accountId, start: start, end: end)
        let (workersTotal, pagesTotal) = try await (workers, pagesFunctions)
        return RequestUsage(requests: workersTotal + (pagesTotal ?? 0), isMissingPagesFunctions: pagesTotal == nil)
    }

    private func pagesFunctionsTotal(accountId: String, start: Date, end: Date) async throws -> Int? {
        do {
            return try await requestTotal(
                accountId: accountId,
                dataset: "pagesFunctionsInvocationsAdaptiveGroups",
                start: start,
                end: end
            )
        } catch let error as CloudflareError where error.isDatasetUnavailable {
            return 0
        } catch {
            try Task.checkCancellation()
            return nil
        }
    }

    private func requestTotal(accountId: String, dataset: String, start: Date, end: Date) async throws -> Int {
        let query = """
        {
          viewer {
            accounts(filter: { accountTag: "\(accountId)" }) {
              \(dataset)(limit: 10000, filter: { datetime_geq: "\(start.formatted(.iso8601))", datetime_leq: "\(end.formatted(.iso8601))" }) {
                sum { requests }
              }
            }
          }
        }
        """
        let data: ViewerData<AccountsViewer<RequestTotalAccount>> = try await graphQL(query)
        let account = data.viewer.accounts.first
        let groups = account?.workersInvocationsAdaptive ?? account?.pagesFunctionsInvocationsAdaptiveGroups ?? []
        return groups.reduce(0) { $0 + $1.sum.requests }
    }
}
