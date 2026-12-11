//
//  WidgetOverlayController.swift
//  WidgetPortingAPP
//
//  Created by Niko on 26.12.25.
//

import SwiftUI
import AppKit
import Combine

// MARK: - Overlay State

class WidgetOverlayState: ObservableObject {
    @Published var isPinned: Bool = false
    @Published var isResizing: Bool = false
    @Published var showResizePopover: Bool = false
    @Published var showInfoPopover: Bool = false
    @Published var shouldCloseOverlay: Bool = false
    
    weak var parentWindow: NSWindow?
    weak var widgetManager: WidgetManager?
    var appInfo: AppInfo?
    
    func togglePin() {
        isPinned.toggle()
        parentWindow?.level = isPinned ? .floating : .normal
    }
    
    func closeWindow() {
        parentWindow?.close()
    }
}

// MARK: - Overlay View

struct WidgetOverlayView: View {
    let appInfo: AppInfo
    @ObservedObject var state: WidgetOverlayState
    @State private var dragStartOrigin: CGPoint = .zero
    @State private var dragStartMouseLocation: CGPoint = .zero

    var body: some View {
        if let widgetManager = state.widgetManager {
            SharedWidgetOverlay(
                appInfo: appInfo,
                widgetManager: widgetManager,
                isPinned: $state.isPinned,
                isResizing: $state.isResizing,
                showInfoPopover: $state.showInfoPopover,
                showResizePopover: $state.showResizePopover,
                onDragStart: {
                    guard let window = state.parentWindow else { return }
                    dragStartOrigin = window.frame.origin
                    dragStartMouseLocation = NSEvent.mouseLocation
                },
                onDrag: { _ in
                    guard let window = state.parentWindow else { return }

                    let currentMouseLocation = NSEvent.mouseLocation

                    window.setFrameOrigin(CGPoint(
                        x: dragStartOrigin.x + currentMouseLocation.x - dragStartMouseLocation.x,
                        y: dragStartOrigin.y + currentMouseLocation.y - dragStartMouseLocation.y
                    ))
                },
                onDragEnd: { },
                onClose: { state.closeWindow() },
                onResizeStart: { state.isResizing = true },
                onResizeChange: { _ in },
                onResizeEnd: { state.isResizing = false },
                useLocalCoordinates: true
            )
            .onChange(of: state.showInfoPopover) { isShowing in handlePopoverClose(isShowing) }
            .onChange(of: state.showResizePopover) { isShowing in handlePopoverClose(isShowing) }
        }
    }
    
    private func handlePopoverClose(_ isShowing: Bool) {
        if !isShowing && !NSEvent.modifierFlags.contains(.option) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                if !NSEvent.modifierFlags.contains(.option) {
                    state.shouldCloseOverlay = true
                }
            }
        }
    }
}

// MARK: - Overlay Controller

class WidgetOverlayController {
    /// What a corner drag measures against: the pointer, the window, and the scaling when it began.
    private struct ResizeStart {
        let mouseLocation: NSPoint
        let displaySize: CGSize
        let scaling: WidgetScaling
    }

    private weak var parentWindow: NSWindow?
    private var overlayWindow: NSWindow?
    private var mouseMonitor: Any?
    private var windowObserver: Any?
    private var cancellables = Set<AnyCancellable>()
    private let appInfo: AppInfo
    private let state = WidgetOverlayState()
    private var isCleaningUp = false
    private var parentIsClosing = false
    
    private var resizeStart: ResizeStart?

    init(parentWindow: NSWindow, appInfo: AppInfo, widgetManager: WidgetManager) {
        self.parentWindow = parentWindow
        self.appInfo = appInfo
        state.parentWindow = parentWindow
        state.appInfo = appInfo
        state.widgetManager = widgetManager
        
        state.$shouldCloseOverlay
            .sink { [weak self] shouldClose in
                if shouldClose {
                    self?.hideOverlay()
                    self?.state.shouldCloseOverlay = false
                }
            }
            .store(in: &cancellables)
            
        state.$isPinned
            .sink { [weak self] isPinned in
                self?.parentWindow?.level = isPinned ? .floating : .normal
            }
            .store(in: &cancellables)
        
        windowObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResizeNotification, object: parentWindow, queue: .main
        ) { [weak self] _ in self?.updateOverlayFrame() }
    }
    
    func handleOptionKey(held: Bool) {
        guard !state.showInfoPopover && !state.showResizePopover else { return }
        guard let parent = parentWindow, parent.isKeyWindow else {
            if overlayWindow != nil { hideOverlay() }
            return
        }
        held ? showOverlay() : hideOverlay()
    }
    
    private func showOverlay() {
        guard overlayWindow == nil, let parent = parentWindow else { return }
        
        let hosting = NSHostingController(rootView: WidgetOverlayView(appInfo: appInfo, state: state))
        let overlay = NSWindow(contentRect: parent.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        
        overlay.contentViewController = hosting
        overlay.isOpaque = false
        overlay.backgroundColor = .clear
        overlay.ignoresMouseEvents = false
        overlay.isReleasedWhenClosed = false
        overlay.level = parent.level + 1
        
        parent.addChildWindow(overlay, ordered: .above)
        overlayWindow = overlay
        updateOverlayFrame()
        
        guard parent.isKeyWindow, mouseMonitor == nil else { return }
        mouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]) { [weak self] event in
            self?.handleMouseEvent(event)
            return event
        }
    }
    
    private func handleMouseEvent(_ event: NSEvent) {
        guard let parent = parentWindow, let overlay = overlayWindow, event.window === overlay else { return }
        
        let mouseInScreen = overlay.convertPoint(toScreen: event.locationInWindow)
        let parentFrame = parent.frame
        let cornerSize = min(32, min(parentFrame.width, parentFrame.height) / 3)
        let isInResizeCorner = mouseInScreen.x > parentFrame.maxX - cornerSize && mouseInScreen.y < parentFrame.minY + cornerSize
        
        switch event.type {
        case .leftMouseDown:
            if isInResizeCorner {
                resizeStart = ResizeStart(
                    mouseLocation: mouseInScreen,
                    displaySize: parent.contentLayoutRect.size,
                    scaling: storedScaling()
                )
                state.isResizing = true
            }
        case .leftMouseDragged:
            if let start = resizeStart {
                // Screen coordinates grow upward; a drag measures downward movement as growth.
                let translation = CGSize(
                    width: mouseInScreen.x - start.mouseLocation.x,
                    height: start.mouseLocation.y - mouseInScreen.y
                )
                store(start.scaling.resized(byDragging: translation, from: start.displaySize))
            }
        case .leftMouseUp:
            endResize()
        default: break
        }
    }

    private func endResize() {
        guard resizeStart != nil else { return }
        resizeStart = nil
        state.isResizing = false
    }

    // AppKit delivers the mouse events that reach these two methods on the main thread.
    private func storedScaling() -> WidgetScaling {
        MainActor.assumeIsolated {
            state.widgetManager?.scaling(for: appInfo) ?? .identity
        }
    }

    private func store(_ scaling: WidgetScaling) {
        MainActor.assumeIsolated {
            state.widgetManager?.setScaling(scaling, for: appInfo)
        }
    }
    
    private func hideOverlay() {
        guard !state.showInfoPopover && !state.showResizePopover else { return }
        guard let overlay = overlayWindow else { return }
        guard !isCleaningUp && !parentIsClosing else {
            removeOverlayWindow(overlay)
            return
        }
        
        endResize()

        if let monitor = mouseMonitor {
            NSEvent.removeMonitor(monitor)
            mouseMonitor = nil
        }

        removeOverlayWindow(overlay)
    }

    private func removeOverlayWindow(_ overlay: NSWindow) {
        if !parentIsClosing {
            parentWindow?.removeChildWindow(overlay)
        }
        overlay.orderOut(nil)
        overlay.contentViewController = nil
        if overlayWindow === overlay {
            overlayWindow = nil
        }
    }
    
    private func updateOverlayFrame() {
        guard let parent = parentWindow, let overlay = overlayWindow else { return }
        overlay.setFrame(parent.frame, display: true)
    }
    
    func cleanup() {
        guard !isCleaningUp else { return }
        isCleaningUp = true

        dismissOverlay()
        if let observer = windowObserver {
            NotificationCenter.default.removeObserver(observer)
            windowObserver = nil
        }
    }

    private func dismissOverlay() {
        endResize()
        if let monitor = mouseMonitor {
            NSEvent.removeMonitor(monitor)
            mouseMonitor = nil
        }
        if let overlay = overlayWindow {
            removeOverlayWindow(overlay)
        }
    }

    func parentWindowWillClose() {
        guard !parentIsClosing else { return }
        parentIsClosing = true

        if let monitor = mouseMonitor {
            NSEvent.removeMonitor(monitor)
            mouseMonitor = nil
        }
        if let observer = windowObserver {
            NotificationCenter.default.removeObserver(observer)
            windowObserver = nil
        }
        if let overlay = overlayWindow {
            overlay.orderOut(nil)
            overlay.contentViewController = nil
            overlayWindow = nil
        }
        parentWindow = nil
        state.parentWindow = nil
    }

    deinit { cleanup() }
}
