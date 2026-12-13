//
//  WidgetTweaks.swift
//  WidgetPortingAPP
//
//  Created by Niko on 8.09.25.
//

import Foundation

struct WidgetTweaks: Codable, Hashable {
    var recreateDashboardAPI: Bool = true
    // Optional storage keeps preferences saved before this tweak decodable.
    private(set) var classicControlsEnabled: Bool?
    var classicControls: Bool {
        get { classicControlsEnabled ?? true }
        set { classicControlsEnabled = newValue }
    }
    var injectCSS: Bool = true
    var replaceFileSchemePaths: Bool = true
    var copySupportDirectory: Bool = true
    var fixSelfClosingScriptTags: Bool = true
    var transparentBackground: Bool = true
    var xhrProxyEnabled: Bool = false
    var createBlankLocalizedStrings: Bool = true
    var emulateDashboardControlRegions: Bool = true

    var allowSystemCommands: Bool = true
    var noAskSystemCommands: Bool = false
    
    var useNativeShadow: Bool = false
    
    // Custom window size (nil means use default from Info.plist)
    var customWidth: CGFloat?
    var customHeight: CGFloat?
    var scaling: WidgetScaling?

    func canvasSize(for app: AppInfo) -> CGSize {
        CGSize(width: customWidth ?? app.width, height: customHeight ?? app.height)
    }

    static func defaults() -> WidgetTweaks {
        var tweaks = WidgetTweaks()
        // tahoe fucked up the window shadow
        // default to native shadow on 15 and below
        let majorVersion = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
        if majorVersion >= 26 {
            tweaks.useNativeShadow = false
        } else {
            tweaks.useNativeShadow = true
        }
        return tweaks
    }
}

enum TweaksStore {
    private static func key(for bundleID: String) -> String { "WidgetTweaks::\(bundleID)" }

    static func load(for bundleID: String) -> WidgetTweaks {
        let k = key(for: bundleID)
        guard let data = UserDefaults.standard.data(forKey: k) else { return .defaults() }
        do { return try JSONDecoder().decode(WidgetTweaks.self, from: data) }
        catch { return .defaults() }
    }

    static func save(_ tweaks: WidgetTweaks, for bundleID: String) {
        let k = key(for: bundleID)
        if let data = try? JSONEncoder().encode(tweaks) {
            UserDefaults.standard.set(data, forKey: k)
        }
    }

    static func reset(for bundleID: String) {
        UserDefaults.standard.removeObject(forKey: key(for: bundleID))
    }
}

/// Converts unscaled canvas dimensions to screen points.
struct WidgetScaling: Codable, Hashable {
    /// The smallest and largest scale a widget can have, as percentages of its designed size.
    static let percentRange: ClosedRange<Int> = 50...300

    /// A widget drawn at its designed size.
    static let identity = WidgetScaling()

    // Use whole percentages to avoid rounding up by a point at scales like 110%.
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

    /// Follow the axis with the largest proportional change since the drag began.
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
