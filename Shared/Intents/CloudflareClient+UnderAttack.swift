import CloudflareKit
import Foundation

nonisolated extension CloudflareClient {
    func toggleUnderAttack(zone: ZoneEntity, enabled: Bool) async throws {
        let current = try await zoneSecurityLevel(zoneId: zone.id)
        guard current.isUnderAttack != enabled else { return }
        let key = "SecurityLevel.\(zone.id)"
        if enabled { SharedAccountStore.defaults.set(current.value, forKey: key) }
        let previous = SharedAccountStore.defaults.string(forKey: key) ?? "medium"
        _ = try await setZoneUnderAttack(zoneId: zone.id, enabled: enabled, restoredLevel: previous)
    }
}
