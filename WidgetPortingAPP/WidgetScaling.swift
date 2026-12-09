//
//  WidgetScaling.swift
//  WidgetPortingAPP
//

import CoreGraphics
import Foundation

/// How large a widget is drawn compared with the size its author designed it for.
///
/// A widget lays itself out in its own units: the `Width` and `Height` from its Info.plist.
/// The scale converts those units into screen points. The web view zooms the page by the same
/// amount, so the widget's own code keeps seeing the size it was designed for.
struct WidgetScaling: Codable, Hashable {
    /// The smallest and largest scale a widget can have, as percentages of its designed size.
    static let percentRange: ClosedRange<Int> = 50...300

    /// A widget drawn at its designed size.
    static let identity = WidgetScaling()

    /// The scale as a percentage of the designed size. Always inside `percentRange`.
    ///
    /// The scale is stored as a whole percentage so that sizes are computed from whole numbers.
    /// A fraction such as 1.1 has no exact binary form, and 200 × 1.1 would come out slightly
    /// above 220.
    private(set) var percent: Int

    /// When true, text keeps its designed size while everything else is scaled.
    var keepsTextSize: Bool

    init(percent: Int = 100, keepsTextSize: Bool = false) {
        self.percent = Self.clamped(percent)
        self.keepsTextSize = keepsTextSize
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            percent: try container.decode(Int.self, forKey: .percent),
            keepsTextSize: try container.decode(Bool.self, forKey: .keepsTextSize)
        )
    }

    /// The zoom the web view applies to the whole page.
    var pageZoom: CGFloat { CGFloat(percent) / 100 }

    /// The zoom the web view applies to text only, on top of `pageZoom`.
    var textZoom: CGFloat { keepsTextSize ? 100 / CGFloat(percent) : 1 }

    /// The same scaling with a different percentage, limited to `percentRange`.
    func withPercent(_ newPercent: Int) -> WidgetScaling {
        WidgetScaling(percent: newPercent, keepsTextSize: keepsTextSize)
    }

    /// The size on screen, in whole points, of content that measures `contentSize` in widget units.
    ///
    /// Sizes round up to whole points, because a window holds a whole number of points and
    /// must not be smaller than the content it shows.
    func displaySize(for contentSize: CGSize) -> CGSize {
        CGSize(
            width: displayLength(contentSize.width).rounded(.up),
            height: displayLength(contentSize.height).rounded(.up)
        )
    }

    /// The length on screen, in points, of a length measured in widget units.
    func displayLength(_ length: CGFloat) -> CGFloat {
        length * CGFloat(percent) / 100
    }

    /// The scaling that results from dragging a widget's bottom-right corner.
    ///
    /// The widget keeps its proportions. It follows whichever direction the pointer moved
    /// further, measured against the widget's size when the drag began.
    ///
    /// - Parameters:
    ///   - translation: How far the pointer has moved since the drag began, in screen points.
    ///     Positive width is rightward and positive height is downward.
    ///   - displaySize: The widget's size on screen when the drag began. `self` is the scaling
    ///     that was in effect at that moment.
    func resized(byDragging translation: CGSize, from displaySize: CGSize) -> WidgetScaling {
        guard displaySize.width > 0, displaySize.height > 0 else { return self }
        let widthRatio = (displaySize.width + translation.width) / displaySize.width
        let heightRatio = (displaySize.height + translation.height) / displaySize.height
        let ratio = abs(widthRatio - 1) >= abs(heightRatio - 1) ? widthRatio : heightRatio
        let target = (CGFloat(percent) * ratio).rounded()
        let limited = min(max(target, CGFloat(Self.percentRange.lowerBound)), CGFloat(Self.percentRange.upperBound))
        return withPercent(Int(limited))
    }

    private static func clamped(_ percent: Int) -> Int {
        min(max(percent, percentRange.lowerBound), percentRange.upperBound)
    }
}
