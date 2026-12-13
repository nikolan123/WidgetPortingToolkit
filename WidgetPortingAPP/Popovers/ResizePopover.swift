//
//  ResizePopover.swift
//  WidgetPortingAPP
//
//  Created by Niko on 25.12.25.
//

import SwiftUI
import WebKit

struct ResizePopover: View {
    let appInfo: AppInfo
    @ObservedObject var widgetManager: WidgetManager
    let liveUpdate: Bool
    @State private var percent: CGFloat
    @State private var canvas: CGSize

    init(appInfo: AppInfo, widgetManager: WidgetManager, liveUpdate: Bool = true) {
        self.appInfo = appInfo
        self.widgetManager = widgetManager
        self.liveUpdate = liveUpdate
        _percent = State(initialValue: CGFloat(widgetManager.scaling(for: appInfo).percent))
        _canvas = State(initialValue: widgetManager.canvasSize(for: appInfo))
    }

    var body: some View {
        let scaling = widgetManager.scaling(for: appInfo)
        let range = CGFloat(WidgetScaling.percentRange.lowerBound)...CGFloat(WidgetScaling.percentRange.upperBound)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Resize Widget").font(.headline)
                Spacer()
                Button("Reset Scale") { widgetManager.setScaling(.identity, for: appInfo) }
            }
            adjustment("Scale", value: $percent, range: range, inputRange: range, unit: "%") {
                widgetManager.setScaling(scaling.withPercent(Int(percent)), for: appInfo)
            }
            if WKWebView.supportsTextZoom {
                Toggle("Keep text at its original size", isOn: Binding(
                    get: { scaling.keepsTextSize },
                    set: { enabled in
                        var updated = scaling
                        updated.keepsTextSize = enabled
                        widgetManager.setScaling(updated, for: appInfo)
                    }
                ))
            }

            Divider()

            HStack {
                Text("Canvas Size").font(.headline)
                Spacer()
                Button("Reset Canvas") {
                    canvas = CGSize(width: appInfo.width, height: appInfo.height)
                    saveCanvas()
                }
            }
            Text("Adjust the area available to the widget before scaling. Use this if content is clipped or has extra space.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            adjustment("Width", value: $canvas.width, action: saveCanvas)
            adjustment("Height", value: $canvas.height, action: saveCanvas)
        }
        .padding()
        .frame(width: 350)
        .onChange(of: scaling) { percent = CGFloat($0.percent) }
        .onChange(of: widgetManager.canvasSize(for: appInfo)) { canvas = $0 }
    }

    private func saveCanvas() {
        widgetManager.setCanvasSize(canvas, for: appInfo)
    }

    private func adjustment(_ label: String, value: Binding<CGFloat>,
                            range: ClosedRange<CGFloat> = 100...800,
                            inputRange: ClosedRange<CGFloat> = 1...16384, unit: String = "pt",
                            action: @escaping () -> Void) -> some View {
        HStack {
            Text(label).frame(width: 50, alignment: .leading)
            Slider(value: Binding(
                get: { min(max(value.wrappedValue, range.lowerBound), range.upperBound) },
                set: { newValue in
                    value.wrappedValue = newValue.rounded()
                    if liveUpdate { action() }
                }
            ), in: range) { editing in
                if !editing && !liveUpdate { action() }
            }
            .accessibilityLabel(label)
            TextField(label, value: value, formatter: NumberFormatter())
                .textFieldStyle(.roundedBorder)
                .frame(width: 60)
                .onSubmit {
                    // Manual canvas entries can exceed the slider range.
                    value.wrappedValue = min(max(value.wrappedValue.rounded(), inputRange.lowerBound), inputRange.upperBound)
                    action()
                }
            Text(unit).frame(width: 18)
        }
    }
}
