import CloudflareKit
import Foundation

nonisolated enum IntentContext {
    static func client(accountId: String) throws -> CloudflareClient {
        try SharedAccountStore.client(accountID: accountId)
    }

    static func client(zone: ZoneEntity) throws -> CloudflareClient {
        guard let accountID = zone.accountId else { throw IntentError.zoneNotFound }
        return try client(accountId: accountID)
    }
}
