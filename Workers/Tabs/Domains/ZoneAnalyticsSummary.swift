import CloudflareKit
import SwiftUI

struct ZoneAnalyticsSummary: View {
    let client: CloudflareClient
    let zoneId: String
    let range: AnalyticsRange

    @State private var analytics: CachedResource<[ZoneAnalyticsPoint]>
    @State private var outcomes: CachedResource<[ZoneOutcomePoint]>
    @State private var uniqueVisitors: CachedResource<Int>

    init(client: CloudflareClient, zoneId: String, range: AnalyticsRange) {
        self.client = client
        self.zoneId = zoneId
        self.range = range
        _analytics = State(initialValue: CachedResource(key: "zone-analytics-\(zoneId)-\(range.rawValue)"))
        _outcomes = State(initialValue: CachedResource(key: "zone-outcomes-\(zoneId)-\(range.rawValue)"))
        _uniqueVisitors = State(initialValue: CachedResource(key: "zone-uniques-\(zoneId)-\(range.rawValue)"))
    }

    var body: some View {
        Group {
            AnalyticsSectionStatus(resource: analytics, minHeight: 160)
            if let points = analytics.value {
                if analytics.error == nil, let error = outcomes.error ?? uniqueVisitors.error {
                    SavedDataErrorLabel(title: .sharedSomeDataNotUpdated, error: error)
                }
                ZoneTrafficContent(points: points, outcomes: outcomes.value, uniqueVisitors: uniqueVisitors.value, range: range)
            }
        }
        .task {
            async let analyticsRefresh = analytics.refresh {
                try await client.zoneAnalytics(zoneIds: [zoneId], range: range)
            }
            async let outcomesRefresh = outcomes.refresh {
                try await client.zoneRequestOutcomes(zoneId: zoneId, range: range)
            }
            async let uniqueVisitorsRefresh = uniqueVisitors.refresh {
                try await client.zoneUniqueVisitors(zoneId: zoneId, range: range)
            }
            _ = await (analyticsRefresh, outcomesRefresh, uniqueVisitorsRefresh)
        }
    }
}
