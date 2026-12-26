import Foundation

extension OperationTests {
    static func testRecordsAndAnalytics(client: CloudflareClient, fixtures: RequestFixtures, demo: CloudflareClient) async throws {
        fixtures.enqueue(json: #"{"success":true,"result":[]}"#)
        _ = try await client.r2Objects(accountId: "account", bucketName: "bucket", prefix: "a+b c/")
        let prefixQuery = fixtures.lastRequest.url!.query(percentEncoded: true)!
        precondition(prefixQuery.contains("prefix=a%2Bb%20c/") && !prefixQuery.contains("+"))

        precondition(JSONValue.number(1e19).displayText == "1e+19")
        precondition(JSONValue.number(42).displayText == "42" && JSONValue.number(1.5).displayText == "1.5")

        try await testRecords(client: client, fixtures: fixtures, demo: demo)
        try await testAnalytics(client: client, fixtures: fixtures, demo: demo)
        try await testRequestUsage(client: client, fixtures: fixtures)
        await testPageOperationQueue()
        try await testKVKeyList()
    }

    private static func testRecords(client: CloudflareClient, fixtures: RequestFixtures, demo: CloudflareClient) async throws {
        let json = #"{"id":"record","type":"A","name":"example.com","content":"192.0.2.1","ttl":300,"proxied":false,"comment":"Old","tags":["team:web"],"settings":{"ipv4_only":true}}"#
        let original = try CloudflareJSON.makeDecoder().decode(DNSRecord.self, from: Data(json.utf8))
        var input = DNSRecordInput(record: original)
        input.ttl = 600
        input.comment = nil
        fixtures.enqueue(json: #"{"success":true,"result":\#(json)}"#)
        _ = try await client.updateDNSRecord(zoneId: "zone", original: original, record: input)
        precondition(fixtures.lastRequest.httpMethod == "PATCH", "PUT would erase tags and settings")
        precondition(fixtures.lastRequest.url?.path == "/client/v4/zones/zone/dns_records/record")
        let edit = try requestBody(fixtures)
        precondition(edit["ttl"] as? Int == 600 && edit["comment"] as? String == "")
        precondition(edit["content"] as? String == "192.0.2.1" && edit["data"] == nil)

        fixtures.enqueue(json: #"{"success":true,"result":\#(json)}"#)
        let service = DNSRecordInput(type: "SRV", name: "_sip._tcp", content: "5 5060 sip.example.com", priority: 10)
        _ = try await client.createDNSRecord(zoneId: "zone", record: service)
        let serviceBody = try requestBody(fixtures)
        let serviceData = serviceBody["data"] as! [String: Any]
        precondition(serviceData["priority"] as? Int == 10 && serviceData["weight"] as? Int == 5)
        precondition(serviceData["port"] as? Int == 5060 && serviceData["target"] as? String == "sip.example.com")
        precondition(serviceBody["content"] == nil)

        fixtures.enqueue(json: #"{"success":true,"result":\#(json)}"#)
        let authority = DNSRecordInput(type: "CAA", name: "@", content: #"0 issue "letsencrypt.org""#)
        _ = try await client.createDNSRecord(zoneId: "zone", record: authority)
        let authorityData = try requestBody(fixtures)["data"] as! [String: Any]
        precondition(authorityData["flags"] as? Int == 0 && authorityData["tag"] as? String == "issue")
        precondition(authorityData["value"] as? String == "letsencrypt.org")

        precondition(!DNSRecordInput(type: "CAA", name: "@", content: "letsencrypt.org").canSave(replacing: nil))
        precondition(!DNSRecordInput(type: "SRV", name: "@", content: "5 sip.example.com", priority: 1).canSave(replacing: nil))

        let pasted = DNSRecordInput(type: "SRV", name: "_sip._tcp", content: "20 5 5060 sip.example.com", priority: 10)
        precondition(pasted.contentPriority == 20 && service.contentPriority == nil && authority.contentPriority == nil)
        fixtures.enqueue(json: #"{"success":true,"result":\#(json)}"#)
        _ = try await client.createDNSRecord(zoneId: "zone", record: pasted)
        let pastedBody = try requestBody(fixtures)
        let pastedData = pastedBody["data"] as! [String: Any]
        precondition(pastedBody["priority"] as? Int == 20 && pastedData["priority"] as? Int == 20)
        precondition(pastedData["weight"] as? Int == 5 && pastedData["port"] as? Int == 5060)
        for malformed in ["abc", "1.5", "-1", "65536"] {
            let input = DNSRecordInput(type: "SRV", name: "@", content: "\(malformed) 5 5060 sip.example.com", priority: 10)
            precondition(!input.canSave(replacing: nil), "A malformed priority must not fall back to the field")
        }

        let zone = try await demo.zones(accountId: "8d2c4f1e9a7b4c3d5e6f708192a3b4c5")[0]
        let created = try await demo.createDNSRecord(zoneId: zone.id, record: authority)
        precondition(created.content == authority.content)
    }

    private static func testAnalytics(client: CloudflareClient, fixtures: RequestFixtures, demo: CloudflareClient) async throws {
        var losAngeles = Calendar(identifier: .gregorian)
        losAngeles.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let day = CloudflareJSON.parseDate("2026-12-24")!
        let start = AnalyticsBucket.day.start(of: day, in: losAngeles)
        precondition(losAngeles.dateComponents([.year, .month, .day, .hour], from: start)
            == DateComponents(year: 2026, month: 12, day: 24, hour: 0), "A UTC day must keep its date in every time zone")
        precondition(AnalyticsRange.week.zoneTrafficBucket == .day && AnalyticsRange.week.bucket == .hour)

        fixtures.enqueue(json: #"{"data":{"viewer":{"zones":[{"httpRequests1dGroups":[{"uniq":{"uniques":7}}]}]}}}"#)
        let visitors = try await client.zoneUniqueVisitors(zoneId: "zone", range: .week)
        precondition(visitors == 7)
        let query = try requestBody(fixtures)["query"] as! String
        precondition(query.contains("httpRequests1dGroups") && !query.contains("dimensions"))

        let zone = try await demo.zones(accountId: "8d2c4f1e9a7b4c3d5e6f708192a3b4c5")[0]
        for range in AnalyticsRange.allCases {
            let points = try await demo.zoneAnalytics(zoneIds: [zone.id], range: range)
            let demoVisitors = try await demo.zoneUniqueVisitors(zoneId: zone.id, range: range)
            precondition(!points.isEmpty && demoVisitors > 0)
        }
    }

    private static func testRequestUsage(client: CloudflareClient, fixtures: RequestFixtures) async throws {
        let unavailable = #"{"data":null,"errors":[{"message":"account 'account' does not have access to the path. Refer to the documentation"}]}"#
        let allUnavailable = #"{"data":null,"errors":[{"message":"account 'account' does not have access to the path"},{"message":"account 'account' does not have access to the path. Refer to the documentation"}]}"#
        let unauthorized = #"{"data":null,"errors":[{"message":"not authorized for that account"}]}"#
        let mixed = #"{"data":null,"errors":[{"message":"not authorized for that account"},{"message":"account 'account' does not have access to the path. Refer to the documentation"}]}"#
        let overloaded = #"{"data":null,"errors":[{"message":"unable to execute query, please try again later"}]}"#
        let pages = #"{"data":{"viewer":{"accounts":[{"pagesFunctionsInvocationsAdaptiveGroups":[{"sum":{"requests":5}}]}]}}}"#
        precondition(!CloudflareError.graphQL(messages: []).isDatasetUnavailable)
        let cases: [(status: Int, json: String, requests: Int, isMissing: Bool)] = [
            (200, pages, 15, false),
            (200, unavailable, 10, false),
            (200, allUnavailable, 10, false),
            (403, unavailable, 10, false),
            (200, mixed, 10, true),
            (403, mixed, 10, true),
            (403, unauthorized, 10, true),
            (403, "{}", 10, true),
            (200, overloaded, 10, true),
            (429, "{}", 10, true)
        ]
        for testCase in cases {
            fixtures.enqueue(
                json: #"{"data":{"viewer":{"accounts":[{"workersInvocationsAdaptive":[{"sum":{"requests":10}}]}]}}}"#,
                whenBodyContains: "workersInvocationsAdaptive"
            )
            fixtures.enqueue(status: testCase.status, json: testCase.json, whenBodyContains: "pagesFunctionsInvocationsAdaptiveGroups")
            let usage = try await client.requestUsage(accountId: "account", since: .now.addingTimeInterval(-3600))
            precondition(usage.requests == testCase.requests && usage.isMissingPagesFunctions == testCase.isMissing)
        }
    }

    @MainActor
    private static func testPageOperationQueue() async {
        let queue = PageOperationQueue()
        var events: [String] = []
        var additionalPages: [String] = []
        var nextCursor: String? = "stale-cursor"
        var releaseReload: CheckedContinuation<Void, Never>?

        let reloadTask = Task { @MainActor in
            await queue.run {
                events.append("reload-start")
                await withCheckedContinuation { continuation in
                    releaseReload = continuation
                }
                additionalPages = []
                nextCursor = "fresh-cursor"
                events.append("reload-end")
            }
        }
        while releaseReload == nil {
            await Task.yield()
        }

        var loadMoreQueued = false
        let loadMoreTask = Task { @MainActor in
            loadMoreQueued = true
            await queue.run {
                events.append("loadMore-start")
                precondition(nextCursor == "fresh-cursor", "Load More must wait for refresh and use the fresh cursor")
                additionalPages.append("page-2")
                nextCursor = "cursor-2"
                events.append("loadMore-end")
            }
        }
        while !loadMoreQueued {
            await Task.yield()
        }
        precondition(events == ["reload-start"], "Load More must not start while refresh is running")

        releaseReload?.resume()
        await reloadTask.value
        await loadMoreTask.value
        precondition(events == ["reload-start", "reload-end", "loadMore-start", "loadMore-end"])
        precondition(additionalPages == ["page-2"] && nextCursor == "cursor-2")

        events = []
        var reloadedPageCount = -1
        var releaseLoadMore: CheckedContinuation<Void, Never>?
        let secondLoadMore = Task { @MainActor in
            await queue.run {
                events.append("loadMore-start")
                await withCheckedContinuation { continuation in
                    releaseLoadMore = continuation
                }
                additionalPages.append("page-3")
                nextCursor = "cursor-3"
                events.append("loadMore-end")
            }
        }
        while releaseLoadMore == nil {
            await Task.yield()
        }

        var reloadQueued = false
        let secondReload = Task { @MainActor in
            reloadQueued = true
            await queue.run {
                events.append("reload-start")
                reloadedPageCount = additionalPages.count
                events.append("reload-end")
            }
        }
        while !reloadQueued {
            await Task.yield()
        }
        precondition(events == ["loadMore-start"], "Refresh must wait for an active Load More")

        releaseLoadMore?.resume()
        await secondLoadMore.value
        await secondReload.value
        precondition(events == ["loadMore-start", "loadMore-end", "reload-start", "reload-end"])
        precondition(reloadedPageCount == 2, "Refresh must include the page added by the preceding Load More")

        events = []
        var releaseFirst: CheckedContinuation<Void, Never>?
        let firstTask = Task { @MainActor in
            await queue.run {
                events.append("first-start")
                await withCheckedContinuation { continuation in
                    releaseFirst = continuation
                }
                events.append("first-end")
            }
        }
        while releaseFirst == nil {
            await Task.yield()
        }

        var middleQueued = false
        let cancelledMiddleTask = Task { @MainActor in
            middleQueued = true
            await queue.run {
                events.append("middle-should-not-run")
            }
        }
        while !middleQueued {
            await Task.yield()
        }

        var thirdQueued = false
        let thirdTask = Task { @MainActor in
            thirdQueued = true
            await queue.run {
                events.append("third-start")
                events.append("third-end")
            }
        }
        while !thirdQueued {
            await Task.yield()
        }

        cancelledMiddleTask.cancel()
        await Task.yield()
        precondition(events == ["first-start"], "Cancelling a queued operation must not let a later one overlap")

        releaseFirst?.resume()
        await firstTask.value
        await cancelledMiddleTask.value
        await thirdTask.value
        precondition(events == ["first-start", "first-end", "third-start", "third-end"])
    }

    private static func requestBody(_ fixtures: RequestFixtures) throws -> [String: Any] {
        try JSONSerialization.jsonObject(with: fixtures.lastRequest.httpBody!) as! [String: Any]
    }
}
