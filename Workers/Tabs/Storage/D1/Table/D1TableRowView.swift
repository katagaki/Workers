import CloudflareKit
import SwiftUI

struct D1TableRowView: View {
    let row: [JSONValue]
    let widths: [CGFloat]

    var body: some View {
        TableRowLayout {
            ForEach(Array(widths.enumerated()), id: \.offset) { index, width in
                let value = index < row.count ? row[index] : .null
                Text(value.displayText)
                    .foregroundStyle(value == .null ? .tertiary : .primary)
                    .lineLimit(1)
                    .frame(width: width, alignment: .leading)
            }
        }
    }
}
