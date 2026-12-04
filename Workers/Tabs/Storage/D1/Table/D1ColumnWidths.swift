import CloudflareKit
import SwiftUI

enum D1ColumnWidths {
    private static let characterWidth: CGFloat = 7.5
    private static let minimumWidth: CGFloat = 56
    private static let maximumWidth: CGFloat = 280
    private static let sampleSize = 100

    static func estimate(columns: [String], rows: [[JSONValue]], scale: CGFloat) -> [CGFloat] {
        let sample = rows.prefix(sampleSize)
        return columns.indices.map { index in
            let longestValue = sample.reduce(0) { longest, row in
                guard index < row.count else { return longest }
                return max(longest, row[index].displayText.count)
            }
            let characters = max(columns[index].count, longestValue)
            let width = CGFloat(characters) * characterWidth
            return min(max(width, minimumWidth), maximumWidth) * scale
        }
    }

    static func filling(_ widths: [CGFloat], to viewportWidth: CGFloat) -> [CGFloat] {
        guard let last = widths.indices.last else { return widths }
        var filled = widths
        filled[last] += max(0, viewportWidth - TableMetrics.contentWidth(of: widths))
        return filled
    }
}
