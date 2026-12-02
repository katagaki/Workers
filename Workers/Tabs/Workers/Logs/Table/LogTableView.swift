import SwiftUI

struct LogTableView: View {
    let columns: [LogTableColumn]
    let rows: [LogTableRow]

    @ScaledMetric(relativeTo: .footnote) private var widthScale: CGFloat = 1

    private func columnWidths(viewportWidth: CGFloat) -> [LogTableColumn: CGFloat] {
        var widths = Dictionary(uniqueKeysWithValues: columns.map { ($0, $0.width * widthScale) })
        let usedWidth = TableMetrics.contentWidth(of: Array(widths.values))
        widths[.message, default: 0] += max(0, viewportWidth - usedWidth)
        return widths
    }

    var body: some View {
        let uniqueRows = Self.uniquelyIdentified(rows)
        ScrollingTable(showsHeader: !rows.isEmpty) { viewportWidth in
            let widths = columnWidths(viewportWidth: viewportWidth)
            TableHeaderLayout {
                ForEach(columns) { column in
                    Text(column.title)
                        .lineLimit(1)
                        .frame(width: widths[column], alignment: .leading)
                        .accessibilityAddTraits(.isHeader)
                }
            }
        } rows: { viewportWidth in
            let widths = columnWidths(viewportWidth: viewportWidth)
            ForEach(uniqueRows, id: \.id) { row in
                NavigationLink(value: row.destination) {
                    LogTableRowView(row: row, columns: columns, widths: widths)
                }
                .buttonStyle(TableRowButtonStyle())
            }
        }
    }

    // Cloudflare can return several events sharing one id, and duplicate ids leave blank rows in a LazyVStack
    private static func uniquelyIdentified(_ rows: [LogTableRow]) -> [LogTableRow] {
        var occurrences: [String: Int] = [:]
        return rows.map { row in
            let count = occurrences[row.id, default: 0]
            occurrences[row.id] = count + 1
            guard count > 0 else { return row }
            return LogTableRow(
                id: "\(row.id)-\(count)",
                destination: row.destination,
                severity: row.severity,
                values: row.values
            )
        }
    }
}
