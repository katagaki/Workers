import SwiftUI

struct SavedDataErrorLabel: View {
    let error: Error

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(.sharedShowingSavedData)
                Text(error.localizedDescription)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
        }
    }
}
