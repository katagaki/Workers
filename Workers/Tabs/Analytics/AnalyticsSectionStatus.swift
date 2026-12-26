import SwiftUI

struct AnalyticsSectionStatus<Value: Codable>: View {
    let resource: CachedResource<Value>
    var minHeight: CGFloat = 120

    var body: some View {
        if resource.value == nil {
            if let error = resource.error {
                Label(error.localizedDescription, systemImage: "exclamationmark.triangle")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: minHeight)
            }
        } else if let error = resource.error {
            SavedDataErrorLabel(error: error)
        }
    }
}
