//
//  WebView.swift
//  WidgetPortingAPP
//
//  Created by Niko on 8.09.25.
//

import SwiftUI
import WebKit

struct WebView: NSViewRepresentable {
    let appInfo: AppInfo
    let tweaks: WidgetTweaks
    let scaling: WidgetScaling
    let contentSize: CGSize
    let windowInstanceID: UUID?
    /// Called when the widget asks for a new content size through window.resizeTo.
    /// The size is in the widget's own units, before scaling.
    let onContentSizeRequest: (CGSize) -> Void

    init(
        appInfo: AppInfo,
        tweaks: WidgetTweaks,
        scaling: WidgetScaling,
        contentSize: CGSize,
        windowInstanceID: UUID? = nil,
        onContentSizeRequest: @escaping (CGSize) -> Void
    ) {
        self.appInfo = appInfo
        self.tweaks = tweaks
        self.scaling = scaling
        self.contentSize = contentSize
        self.windowInstanceID = windowInstanceID
        self.onContentSizeRequest = onContentSizeRequest
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(
            appInfo: appInfo,
            tweaks: tweaks,
            windowInstanceID: windowInstanceID,
            onContentSizeRequest: onContentSizeRequest
        )
    }

    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        let controller = configuration.userContentController
        let namespace = context.coordinator.namespace

        configuration.preferences.setValue(true, forKey: "developerExtrasEnabled") // devtools

        if let fontScript = DashboardFonts.styleScript(
            for: appInfo.fontFiles,
            in: appInfo.tempFolder,
            localWidget: true
        ) {
            controller.addUserScript(
                WKUserScript(source: fontScript, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
            )
        }

        // load preferences from UserDefaults and expose them
        let existingPrefs = (UserDefaults.standard.dictionary(forKey: namespace) ?? [:]) as NSDictionary
        let prefsData = (try? JSONSerialization.data(withJSONObject: existingPrefs, options: [])) ?? Data()
        let prefsJSONString = String(data: prefsData, encoding: .utf8) ?? "{}"

        if tweaks.xhrProxyEnabled {
            if let nativeXHRBootstrap = loadJSFromBundle(named: "XHRBridge") {
                controller.addUserScript(
                    WKUserScript(
                        source: nativeXHRBootstrap,
                        injectionTime: .atDocumentStart,
                        forMainFrameOnly: false
                    )
                )
                controller.add(context.coordinator, name: "nativeXHR_send")
                controller.add(context.coordinator, name: "nativeXHR_abort")
            }
        }

        // inject dashboard api
        if tweaks.recreateDashboardAPI {
            if let widgetBridgeBootstrap = loadJSFromBundle(named: "DashboardAPI"),
               let widgetShims = loadJSFromBundle(named: "WidgetShims") {

                // inject prefs dynamically by replacing placeholder
                let widgetIdentifier = appInfo.bundleIdentifier + "_" + appInfo.id
                let dashboardScript = "window.__widgetCanvas = {width: \(contentSize.width), height: \(contentSize.height)};\n" + widgetBridgeBootstrap
                    .replacingOccurrences(of: "__WIDGET_PREFS__", with: prefsJSONString)
                    .replacingOccurrences(of: "__WIDGET_IDENTIFIER__", with: widgetIdentifier)

                // Inject DashboardAPI
                controller.addUserScript(
                    WKUserScript(
                        source: dashboardScript,
                        injectionTime: .atDocumentStart,
                        forMainFrameOnly: true
                    )
                )

                // Inject WidgetShims
                controller.addUserScript(
                    WKUserScript(
                        source: widgetShims,
                        injectionTime: .atDocumentStart,
                        forMainFrameOnly: true
                    )
                )

                if tweaks.emulateDashboardControlRegions,
                   let dragRegions = loadJSFromBundle(named: "DashboardDragRegions") {
                    let dragRegionsScript = dragRegions.replacingOccurrences(
                        of: "__DASHBOARD_REGION_CSS__",
                        with: dashboardRegionCSSJSONString(for: appInfo.tempFolder)
                    )
                    controller.addUserScript(
                        WKUserScript(
                            source: dragRegionsScript,
                            injectionTime: .atDocumentEnd,
                            forMainFrameOnly: true
                        )
                    )
                }

                // Add message handlers
                controller.add(context.coordinator, name: "openURL")
                controller.add(context.coordinator, name: "openApplication")
                controller.add(context.coordinator, name: "setPreferenceForKey")
                controller.add(context.coordinator, name: "prepareForTransition")
                controller.add(context.coordinator, name: "performTransition")
                controller.add(context.coordinator, name: "resizeTo")
                controller.add(context.coordinator, name: "dashboardDragStart")
                controller.add(context.coordinator, name: "dashboardDragEnd")
            }
        }
        
        if tweaks.recreateDashboardAPI && tweaks.allowSystemCommands {
            if let rawSystemInjectScript = loadJSFromBundle(named: "SystemInject") {
                let systemInjectScript = rawSystemInjectScript.replacingOccurrences(
                    of: "__WIDGET_SYSTEM_SCHEME_ENABLED__",
                    with: "true"
                )
                controller.addUserScript(
                    WKUserScript(
                        source: systemInjectScript,
                        injectionTime: .atDocumentStart,
                        forMainFrameOnly: true
                    )
                )
                
                controller.add(context.coordinator, name: "systemCommand")
            }

            // Register URL scheme handler for synchronous widget.system() calls
            let schemeHandler = SystemSchemeHandler(appInfo: appInfo, noAsk: tweaks.noAskSystemCommands)
            configuration.setURLSchemeHandler(schemeHandler, forURLScheme: "widget-system")
        }

        if tweaks.classicControls, let source = loadJSFromBundle(named: "ClassicControls") {
            controller.addUserScript(
                WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true)
            )
        }

        // css injection
        if tweaks.injectCSS {
            if let cssInjection = loadJSFromBundle(named: "InjectCSS") {
                controller.addUserScript(
                    WKUserScript(
                        source: cssInjection,
                        injectionTime: .atDocumentEnd,
                        forMainFrameOnly: true
                    )
                )
            }
        }

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.wantsLayer = true
        webView.navigationDelegate = context.coordinator

        webView.setValue(tweaks.transparentBackground ? false : true, forKey: "drawsBackground")

        context.coordinator.webView = webView
        context.coordinator.apply(scaling, size: contentSize)

        webView.loadFileURL(appInfo.htmlURL, allowingReadAccessTo: appInfo.tempFolder)
        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        // Scaling follows changes while the widget is open; re-open window to apply updated tweaks.
        context.coordinator.onContentSizeRequest = onContentSizeRequest
        context.coordinator.apply(scaling, size: contentSize)
    }

    static func dismantleNSView(_ nsView: WKWebView, coordinator: Coordinator) {
        coordinator.teardown()
    }
    
    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        let appInfo: AppInfo
        let tweaks: WidgetTweaks
        let windowInstanceID: UUID?
        let namespace: String
        weak var webView: WKWebView?
        var onContentSizeRequest: (CGSize) -> Void
        private var appliedScaling: WidgetScaling?
        private var canvas: CGSize?
        private var transitionDirection: String?
        private var dragInitialWindowOrigin: CGPoint?
        private var dragInitialMouseLocation: CGPoint?
        private var dragEventMonitor: Any?
        private var windowDragSource: WidgetWindowDragSource?

        // XHR-native management
        private lazy var xhrProxy: NativeXHRProxy? = {
            return tweaks.xhrProxyEnabled ? NativeXHRProxy(owner: self) : nil
        }()

        init(
            appInfo: AppInfo,
            tweaks: WidgetTweaks,
            windowInstanceID: UUID?,
            onContentSizeRequest: @escaping (CGSize) -> Void
        ) {
            self.appInfo = appInfo
            self.tweaks = tweaks
            self.windowInstanceID = windowInstanceID
            self.onContentSizeRequest = onContentSizeRequest
            self.namespace = "WidgetPrefs::" + appInfo.bundleIdentifier + "_" + appInfo.id
            print("Prefs namespace: \(self.namespace)")
        }

        /// Zooms the page so the widget is drawn at `scaling`. The page keeps measuring itself
        /// in its own units, so nothing in the widget needs to know about the zoom.
        func apply(_ scaling: WidgetScaling, size: CGSize) {
            if canvas != size {
                if canvas != nil { syncCanvas(size) }
                canvas = size
            }
            guard scaling != appliedScaling, let webView else { return }
            webView.pageZoom = scaling.pageZoom
            if scaling.keepsTextSize || appliedScaling?.keepsTextSize == true {
                webView.setTextZoom(scaling.textZoom)
            }
            appliedScaling = scaling
        }

        private func syncCanvas(_ size: CGSize) {
            guard tweaks.recreateDashboardAPI else { return }
            webView?.evaluateJavaScript("Object.assign(window.__widgetCanvas || {}, {width: \(size.width), height: \(size.height)})")
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            if let canvas { syncCanvas(canvas) }
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            switch message.name {
            case "openURL":
                if let s = message.body as? String, let u = URL(string: s) {
                    NSWorkspace.shared.open(u)
                }
            case "openApplication":
                guard let bundleIdentifier = message.body as? String else { return }
                openApplication(withBundleIdentifier: bundleIdentifier)
            case "setPreferenceForKey":
                guard let dict = message.body as? [String: Any],
                      let key = dict["key"] as? String else { return }
                print("Setting preference \(key) to \(String(describing: dict["value"]))")
                let val: Any? = dict["value"] is NSNull ? nil : dict["value"]
                var prefs = UserDefaults.standard.dictionary(forKey: namespace) ?? [:]
                if let val { prefs[key] = val } else { prefs.removeValue(forKey: key) }
                UserDefaults.standard.set(prefs, forKey: namespace)

            case "prepareForTransition":
                // Save the requested direction ("toBack" / "toFront")
                transitionDirection = message.body as? String

            case "performTransition":
                guard let webView = webView else { return }
                flipTransition(on: webView, direction: transitionDirection ?? "toBack") {
                    // After animation completes, call back into JS for onshow
                    webView.evaluateJavaScript("""
                      if (typeof window.onshow === 'function') { window.onshow(); }
                    """, completionHandler: nil)
                }
                transitionDirection = nil
                
            case "systemCommand":
                guard let dict = message.body as? [String: Any],
                      let action = dict["action"] as? String,
                      let token = dict["token"] as? String else { return }

                if action == "start" {
                    guard let command = dict["command"] as? String else { return }
                    SystemRunner.runStreaming(command: command, token: token, webView: message.webView!, appInfo: appInfo, noAsk: tweaks.noAskSystemCommands)
                } else if action == "cancel" {
                    SystemRunner.cancel(token: token)
                } else if action == "write" {
                    guard let string = dict["string"] as? String else { return }
                    SystemRunner.write(token: token, string: string)
                } else if action == "close" {
                    SystemRunner.closeStdin(token: token)
                }
                
            case "resizeTo":
                // The widget measures in its own units; whoever shows this web view applies the scaling.
                guard let dict = message.body as? [String: Any],
                      let w = dict["width"] as? CGFloat,
                      let h = dict["height"] as? CGFloat else { return }
                // The bridge already updated its dimensions synchronously in resizeTo.
                let size = CGSize(width: w, height: h)
                canvas = size
                onContentSizeRequest(size)

            case "dashboardDragStart":
                guard tweaks.emulateDashboardControlRegions,
                      let window = webView?.window else { return }
                if window.styleMask.contains(.fullScreen) {
                    postCustomWindowDragNotification(.dashboardCustomWindowDragStart)
                    callDashboardDragHook("onstartdrag")
                } else {
                    beginNativeDashboardDrag(window: window)
                }

            case "dashboardDragEnd":
                if let window = webView?.window, window.styleMask.contains(.fullScreen) {
                    postCustomWindowDragNotification(.dashboardCustomWindowDragEnd)
                    callDashboardDragHook("onenddrag")
                } else {
                    if windowDragSource?.isDragging != true {
                        endNativeDashboardDrag(callEndHook: true)
                    }
                }

            // --- Native XHR handlers ---
            case "nativeXHR_send":
                guard let dict = message.body as? [String: Any],
                      let id = dict["id"] as? Int,
                      let method = dict["method"] as? String,
                      let urlStr = dict["url"] as? String,
                      let url = URL(string: urlStr)
                else { return }

                var request = URLRequest(url: url)
                request.httpMethod = method
                if let headers = dict["headers"] as? [[Any]] {
                    for entry in headers {
                        if entry.count >= 2,
                           let k = entry[0] as? String,
                           let v = entry[1] as? String {
                            request.addValue(v, forHTTPHeaderField: k)
                        }
                    }
                }
                if let body = dict["body"] as? String {
                    request.httpBody = body.data(using: .utf8)
                }
                if let timeout = dict["timeout"] as? Int, timeout > 0 {
                    request.timeoutInterval = TimeInterval(timeout) / 1000.0
                }

                xhrProxy?.start(id: id, request: request)

            case "nativeXHR_abort":
                guard let dict = message.body as? [String: Any],
                      let id = dict["id"] as? Int else { return }
                xhrProxy?.abort(id: id)

            default:
                break
            }
        }

        // XHR -> JS callback
        func sendXHRCallback(_ payload: [String: Any]) {
            guard let webView = webView else { return }
            if let data = try? JSONSerialization.data(withJSONObject: payload, options: []),
               let json = String(data: data, encoding: .utf8) {
                let js = "window.__nativeXHRCallback(\(json));"
                DispatchQueue.main.async {
                    webView.evaluateJavaScript(js, completionHandler: nil)
                }
            }
        }

        // Flip animation
        private func flipTransition(on view: NSView, direction: String, completion: @escaping () -> Void) {
            // Core Animation based flip
            let animation = CATransition()
            animation.type = .init(rawValue: "oglFlip")
            let normalized = direction.lowercased()
            animation.subtype = (normalized == "toback") ? .fromRight : .fromLeft
            animation.duration = 0.6
            animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)

            CATransaction.begin()
            CATransaction.setCompletionBlock(completion)
            view.layer?.add(animation, forKey: "flip")
            CATransaction.commit()
        }

        private func beginNativeDashboardDrag(window: NSWindow) {
            dragInitialWindowOrigin = window.frame.origin
            dragInitialMouseLocation = NSEvent.mouseLocation
            callDashboardDragHook("onstartdrag")

            if dragEventMonitor == nil {
                dragEventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDragged, .leftMouseUp]) { [weak self] event in
                    self?.handleNativeDashboardDragEvent(event)
                    return event
                }
            }
        }

        private func handleNativeDashboardDragEvent(_ event: NSEvent) {
            guard let initialWindowOrigin = dragInitialWindowOrigin,
                  let initialMouseLocation = dragInitialMouseLocation,
                  let window = webView?.window,
                  !window.styleMask.contains(.fullScreen) else {
                endNativeDashboardDrag(callEndHook: false)
                return
            }

            switch event.type {
            case .leftMouseDragged:
                guard windowDragSource == nil, event.window === window, let webView else { return }
                let source = WidgetWindowDragSource(
                    window: window,
                    initialOrigin: initialWindowOrigin,
                    initialMouseLocation: initialMouseLocation
                ) { [weak self] in
                    self?.endNativeDashboardDrag(callEndHook: true)
                }
                windowDragSource = source
                source.begin(from: webView, event: event)
            case .leftMouseUp:
                if windowDragSource?.isDragging != true {
                    endNativeDashboardDrag(callEndHook: true)
                }
            default:
                break
            }
        }

        private func endNativeDashboardDrag(callEndHook: Bool) {
            guard dragInitialWindowOrigin != nil || dragEventMonitor != nil else { return }

            windowDragSource?.abandon()
            windowDragSource = nil
            dragInitialWindowOrigin = nil
            dragInitialMouseLocation = nil

            if let monitor = dragEventMonitor {
                NSEvent.removeMonitor(monitor)
                dragEventMonitor = nil
            }

            if callEndHook {
                callDashboardDragHook("onenddrag")
            }
        }

        private func callDashboardDragHook(_ name: String) {
            webView?.evaluateJavaScript("""
            (function() {
                try {
                    var widgetHook = window.widget && window.widget.\(name);
                    var windowHook = window.\(name);
                    if (typeof widgetHook === 'function') widgetHook();
                    if (typeof windowHook === 'function' && windowHook !== widgetHook) windowHook();
                } catch (e) {}
            })();
            """, completionHandler: nil)
        }

        private func postCustomWindowDragNotification(_ name: Notification.Name) {
            NotificationCenter.default.post(
                name: name,
                object: nil,
                userInfo: customWindowUserInfo([
                    "appIdentifier": appInfo.bundleIdentifier + "_" + appInfo.id
                ])
            )
        }

        private func customWindowUserInfo(_ base: [String: Any]) -> [String: Any] {
            var userInfo = base
            if let windowInstanceID {
                userInfo["windowInstanceID"] = windowInstanceID.uuidString
            }
            return userInfo
        }

        private func openApplication(withBundleIdentifier bundleIdentifier: String) {
            let trimmed = bundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: trimmed) else { return }
            NSWorkspace.shared.openApplication(at: appURL, configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
        }

        func teardown() {
            endNativeDashboardDrag(callEndHook: false)
            if let webView {
                SystemRunner.cancelAll(for: webView)
                webView.stopLoading()
                webView.navigationDelegate = nil
                webView.uiDelegate = nil
            }
            webView = nil
        }

        deinit {
            teardown()
        }
    }
    func loadJSFromBundle(named name: String, inFolder folder: String? = nil) -> String? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "js", subdirectory: folder),
              let data = try? Data(contentsOf: url),
              let js = String(data: data, encoding: .utf8) else {
            print("Failed to load JS file \(name) in folder \(folder ?? "nil")")
            return nil
        }
        return js
    }

    func dashboardRegionCSSJSONString(for folder: URL) -> String {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(at: folder, includingPropertiesForKeys: nil) else { return "[]" }

        var stylesheetSources: [String] = []
        for case let fileURL as URL in enumerator where fileURL.pathExtension.caseInsensitiveCompare("css") == .orderedSame {
            guard let data = try? Data(contentsOf: fileURL) else { continue }
            if let css = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1),
               css.contains("-apple-dashboard-region") {
                stylesheetSources.append(css)
            }
        }

        guard let data = try? JSONSerialization.data(withJSONObject: stylesheetSources, options: []),
              let json = String(data: data, encoding: .utf8) else {
            return "[]"
        }

        return json
    }
}

/// Each desktop window may temporarily override the saved canvas via window.resizeTo.
struct DesktopWidgetView: View {
    let appInfo: AppInfo
    let tweaks: WidgetTweaks
    @ObservedObject var widgetManager: WidgetManager

    /// Called with the content size, in screen points, that the window now needs.
    let onDisplaySizeChange: (_ size: CGSize, _ animated: Bool) -> Void

    @State private var requestedSize: CGSize?

    var body: some View {
        let scaling = widgetManager.scaling(for: appInfo)
        let canvas = widgetManager.canvasSize(for: appInfo)
        let contentSize = requestedSize ?? canvas

        WebView(appInfo: appInfo, tweaks: tweaks, scaling: scaling, contentSize: contentSize) { size in
            requestedSize = size
            onDisplaySizeChange(scaling.displaySize(for: size), true)
        }
        .onChange(of: canvas) { size in
            requestedSize = nil
            onDisplaySizeChange(scaling.displaySize(for: size), false)
        }
        .onChange(of: scaling) { newScaling in
            onDisplaySizeChange(newScaling.displaySize(for: requestedSize ?? canvas), false)
        }
    }
}

extension WKWebView {
    private static let textZoomSetter = NSSelectorFromString("_setTextZoomFactor:")

    /// Whether this version of WebKit can zoom text separately from the rest of the page.
    static var supportsTextZoom: Bool {
        instancesRespond(to: textZoomSetter)
    }

    /// Zooms the page's text without zooming anything else. A factor of 1 draws text at the
    /// size the page asks for.
    ///
    /// WebKit's public API has `pageZoom`, which zooms everything, and nothing for text alone.
    /// This calls WebKit's private `_setTextZoomFactor:`. It does nothing on a version of
    /// WebKit that lacks the method; check `supportsTextZoom` before offering the feature.
    func setTextZoom(_ factor: CGFloat) {
        let selector = Self.textZoomSetter
        guard responds(to: selector) else { return }
        typealias Setter = @convention(c) (AnyObject, Selector, Double) -> Void
        let setter = unsafeBitCast(method(for: selector), to: Setter.self)
        setter(self, selector, Double(factor))
    }
}
