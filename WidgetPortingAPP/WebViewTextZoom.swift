//
//  WebViewTextZoom.swift
//  WidgetPortingAPP
//

import WebKit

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
