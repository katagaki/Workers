import Foundation
import Observation

@Observable
final class CachedResource<Value: Codable> {
    private(set) var value: Value?
    private(set) var isLoading = false
    private(set) var error: Error?

    let key: String

    init(key: String) {
        self.key = key
        if let entry = DiskCache.shared.value(for: key, as: Value.self) {
            value = entry.value
        }
    }

    @discardableResult
    func refresh(_ fetch: () async throws -> Value) async -> Bool {
        guard !isLoading else { return false }
        isLoading = true
        defer { isLoading = false }
        do {
            let fetched = try await fetch()
            value = fetched
            error = nil
            DiskCache.shared.store(fetched, for: key)
            return true
        } catch is CancellationError {
            return false
        } catch let urlError as URLError where urlError.code == .cancelled {
            return false
        } catch {
            self.error = error
            return false
        }
    }

    func update(_ transform: (inout Value) -> Void) {
        guard var current = value else { return }
        transform(&current)
        value = current
        DiskCache.shared.store(current, for: key)
    }
}
