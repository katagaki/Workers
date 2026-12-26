import SwiftUI

struct RefreshErrorSection<Value: Codable>: View {
    let resource: CachedResource<Value>

    var body: some View {
        if let error = resource.error, resource.value != nil {
            Section {
                SavedDataErrorLabel(error: error)
            }
        }
    }
}
