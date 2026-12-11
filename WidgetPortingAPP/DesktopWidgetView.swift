//
//  DesktopWidgetView.swift
//  WidgetPortingAPP
//

import SwiftUI

/// The root view of a widget's own desktop window.
///
/// It keeps the widget's content size in the widget's own units, and reports the window
/// content size that goes with it whenever the content size or the widget's scaling changes.
struct DesktopWidgetView: View {
    let appInfo: AppInfo
    let tweaks: WidgetTweaks
    @ObservedObject var widgetManager: WidgetManager

    /// Called with the content size, in screen points, that the window now needs.
    let onDisplaySizeChange: (_ size: CGSize, _ animated: Bool) -> Void

    @State private var contentSize: CGSize

    init(
        appInfo: AppInfo,
        tweaks: WidgetTweaks,
        widgetManager: WidgetManager,
        onDisplaySizeChange: @escaping (_ size: CGSize, _ animated: Bool) -> Void
    ) {
        self.appInfo = appInfo
        self.tweaks = tweaks
        self.widgetManager = widgetManager
        self.onDisplaySizeChange = onDisplaySizeChange
        self._contentSize = State(initialValue: CGSize(width: appInfo.width, height: appInfo.height))
    }

    var body: some View {
        let scaling = widgetManager.scaling(for: appInfo)

        WebView(appInfo: appInfo, tweaks: tweaks, scaling: scaling) { requestedSize in
            contentSize = requestedSize
        }
        .onChange(of: contentSize) { newContentSize in
            // The widget asked for a new size through window.resizeTo.
            onDisplaySizeChange(scaling.displaySize(for: newContentSize), true)
        }
        .onChange(of: scaling) { newScaling in
            // The user is changing the scale. The window follows without animation so that it
            // tracks the slider or the dragged corner.
            onDisplaySizeChange(newScaling.displaySize(for: contentSize), false)
        }
    }
}
