//
//  WidgetTweaks.swift
//  WidgetPortingAPP
//
//  Created by Niko on 8.09.25.
//

import Foundation

struct WidgetTweaks: Codable, Hashable {
    var recreateDashboardAPI: Bool = true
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

    // How large the widget is drawn, and whether its text keeps its designed size
    var scaling: WidgetScaling = .identity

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

extension WidgetTweaks {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        recreateDashboardAPI = try container.decode(Bool.self, forKey: .recreateDashboardAPI)
        injectCSS = try container.decode(Bool.self, forKey: .injectCSS)
        replaceFileSchemePaths = try container.decode(Bool.self, forKey: .replaceFileSchemePaths)
        copySupportDirectory = try container.decode(Bool.self, forKey: .copySupportDirectory)
        fixSelfClosingScriptTags = try container.decode(Bool.self, forKey: .fixSelfClosingScriptTags)
        transparentBackground = try container.decode(Bool.self, forKey: .transparentBackground)
        xhrProxyEnabled = try container.decode(Bool.self, forKey: .xhrProxyEnabled)
        createBlankLocalizedStrings = try container.decode(Bool.self, forKey: .createBlankLocalizedStrings)
        emulateDashboardControlRegions = try container.decode(Bool.self, forKey: .emulateDashboardControlRegions)
        allowSystemCommands = try container.decode(Bool.self, forKey: .allowSystemCommands)
        noAskSystemCommands = try container.decode(Bool.self, forKey: .noAskSystemCommands)
        useNativeShadow = try container.decode(Bool.self, forKey: .useNativeShadow)
        customWidth = try container.decodeIfPresent(CGFloat.self, forKey: .customWidth)
        customHeight = try container.decodeIfPresent(CGFloat.self, forKey: .customHeight)
        // Tweaks saved before scaling existed have no scaling entry; those widgets keep their designed size.
        scaling = try container.decodeIfPresent(WidgetScaling.self, forKey: .scaling) ?? .identity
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
