import Foundation

/// The split only appears in the wide layout. Keep both headers and reading areas usable.
enum PaneSplit {
    static let handle: CGFloat = 12
    static func width(for proposed: CGFloat, available: CGFloat) -> CGFloat {
        let midpoint = available / 2
        let minimum = min(310, midpoint)
        let rightMinimum = min(338, midpoint)
        return min(available - rightMinimum, max(minimum, proposed.isFinite ? proposed : midpoint))
    }
}
