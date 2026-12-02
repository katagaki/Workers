import SwiftUI

struct LogTableRowView: View {
    let row: LogTableRow
    let columns: [LogTableColumn]
    let widths: [LogTableColumn: CGFloat]

    var body: some View {
        TableRowLayout {
            ForEach(columns) { column in
                cell(for: column)
                    .lineLimit(1)
                    .frame(width: widths[column], alignment: .leading)
            }
        }
    }

    @ViewBuilder
    private func cell(for column: LogTableColumn) -> some View {
        let value = row.values[column] ?? ""
        switch column {
        case .status:
            HStack(spacing: 4) {
                Image(systemName: row.severity.symbol)
                    .foregroundStyle(row.severity.color)
                    .accessibilityLabel(row.severity.accessibilityLabel)
                Text(value)
                    .foregroundStyle(.secondary)
            }
        case .message:
            Text(value)
        default:
            Text(value)
                .foregroundStyle(.secondary)
        }
    }
}
