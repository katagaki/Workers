import SwiftUI

enum TableMetrics {
    static let columnSpacing: CGFloat = 12
    static let horizontalPadding: CGFloat = 16

    static func contentWidth(of widths: some Collection<CGFloat>) -> CGFloat {
        widths.reduce(columnSpacing * CGFloat(max(widths.count - 1, 0)) + horizontalPadding * 2, +)
    }
}
