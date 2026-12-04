import SwiftUI

struct TableRowLayout<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: TableMetrics.columnSpacing) {
                content
            }
            .font(.footnote)
            .padding(.horizontal, TableMetrics.horizontalPadding)
            .padding(.vertical, 12)
            Divider()
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

struct TableHeaderLayout<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: TableMetrics.columnSpacing) {
            content
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(.secondary)
        .padding(.horizontal, TableMetrics.horizontalPadding)
        .padding(.vertical, 8)
    }
}
