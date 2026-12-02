import SwiftUI

struct ScrollingTable<Header: View, Rows: View>: View {
    let showsHeader: Bool
    @ViewBuilder let header: (CGFloat) -> Header
    @ViewBuilder let rows: (CGFloat) -> Rows

    @State private var viewportSize: CGSize = .zero
    @State private var horizontalOffset: CGFloat = 0

    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            LazyVStack(alignment: .leading, spacing: 0) {
                rows(viewportSize.width)
            }
            .frame(minWidth: viewportSize.width, minHeight: viewportSize.height, alignment: .topLeading)
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .onGeometryChange(for: CGSize.self, of: \.size) { viewportSize = $0 }
        .onScrollGeometryChange(for: CGFloat.self) { geometry in
            geometry.contentOffset.x + geometry.contentInsets.leading
        } action: { _, offset in
            horizontalOffset = offset
        }
        // The header lives in a safe area bar so the scroll edge blur extends down through it
        .safeAreaBar(edge: .top, spacing: 0) {
            if showsHeader {
                VStack(spacing: 0) {
                    header(viewportSize.width)
                        .offset(x: -horizontalOffset)
                        .frame(width: viewportSize.width, alignment: .leading)
                        .clipped()
                    Divider()
                }
                .background(.bar, ignoresSafeAreaEdges: .top)
            }
        }
    }
}
