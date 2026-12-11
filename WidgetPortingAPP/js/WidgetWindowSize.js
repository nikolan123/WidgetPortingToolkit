//
//  WidgetWindowSize.js
//  WidgetPortingAPP
//

// Reports the widget's window size to the widget in the widget's own units.
//
// The app shows a widget in a window that measures the widget's size multiplied by its scale,
// and zooms the page by the same amount. WebKit works out window.innerWidth and
// window.innerHeight by dividing the window's size by that zoom and rounding down, which can
// come out one unit away from the widget's real size. A widget that passes those numbers back
// to window.resizeTo would then grow or shrink a little every time it resizes itself.
//
// The app knows the real size: it starts as the size in the widget's Info.plist and changes
// only when the widget calls window.resizeTo.
//
// Only the app's own widget windows load this script. The window of an exported widget can be
// reshaped by the user, so there the page's own measurement is the right answer.
(function () {
    if (window.__widgetWindowSizeInitialized) return;
    window.__widgetWindowSizeInitialized = true;

    var size = { width: __WIDGET_WIDTH__, height: __WIDGET_HEIGHT__ };

    // DashboardAPI.js has already replaced window.resizeTo with the function that asks the app
    // to resize the widget.
    var requestResize = window.resizeTo;

    Object.defineProperty(window, "innerWidth", {
        configurable: true,
        get: function () { return size.width; }
    });

    Object.defineProperty(window, "innerHeight", {
        configurable: true,
        get: function () { return size.height; }
    });

    window.resizeTo = function (width, height) {
        // The app resizes the widget only when both values are numbers; remember the same ones.
        if (typeof width === "number" && typeof height === "number" && isFinite(width) && isFinite(height)) {
            size = { width: width, height: height };
        }
        requestResize.call(window, width, height);
    };
})();
