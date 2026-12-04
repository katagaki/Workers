import SwiftUI

struct D1TableLoadMoreFooter: View {
    let error: String?
    let isLoading: Bool
    let retry: () async -> Void

    var body: some View {
        Group {
            if let error, !isLoading {
                VStack(spacing: 8) {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button(.storageLoadMore) {
                        Task { await retry() }
                    }
                }
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity)
        .padding()
    }
}
