import CloudflareKit
import SwiftUI

struct D1ResultTable<Footer: View>: View {
    let columns: [String]
    let rows: [[JSONValue]]
    @ViewBuilder let footer: Footer

    @ScaledMetric(relativeTo: .footnote) private var widthScale: CGFloat = 1

    var body: some View {
        let baseWidths = D1ColumnWidths.estimate(columns: columns, rows: rows, scale: widthScale)
        ScrollingTable(showsHeader: !rows.isEmpty) { viewportWidth in
            let widths = D1ColumnWidths.filling(baseWidths, to: viewportWidth)
            TableHeaderLayout {
                ForEach(Array(columns.enumerated()), id: \.offset) { index, column in
                    Text(column)
                        .lineLimit(1)
                        .frame(width: widths[index], alignment: .leading)
                        .accessibilityAddTraits(.isHeader)
                }
            }
        } rows: { viewportWidth in
            let widths = D1ColumnWidths.filling(baseWidths, to: viewportWidth)
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                NavigationLink(value: StorageDestination.d1Row(columns: columns, row: row, index: index)) {
                    D1TableRowView(row: row, widths: widths)
                }
                .buttonStyle(TableRowButtonStyle())
            }
            footer
                .frame(width: viewportWidth)
        }
    }
}
