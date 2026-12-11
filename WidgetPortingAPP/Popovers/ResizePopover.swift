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
    @State private var percent: Double
    @State private var keepsTextSize: Bool

    private static let percentRange: ClosedRange<Double> =
        Double(WidgetScaling.percentRange.lowerBound)...Double(WidgetScaling.percentRange.upperBound)

    private static let percentFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.maximumFractionDigits = 0
        return formatter
    }()

    init(appInfo: AppInfo, widgetManager: WidgetManager, liveUpdate: Bool = true) {
        self.appInfo = appInfo
        self.widgetManager = widgetManager
        self.liveUpdate = liveUpdate
        let scaling = widgetManager.scaling(for: appInfo)
        self._percent = State(initialValue: Double(scaling.percent))
        self._keepsTextSize = State(initialValue: scaling.keepsTextSize)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Resize Widget")
                .font(.headline)

            Divider()

            HStack {
                Text("Scale:").frame(width: 50, alignment: .leading)
                if liveUpdate {
                    Slider(value: Binding(
                        get: { percent },
                        set: { newValue in
                            percent = newValue
                            apply()
                        }
                    ), in: Self.percentRange)
                } else {
                    Slider(value: $percent, in: Self.percentRange, onEditingChanged: { editing in
                        if !editing {
                            apply()
                        }
                    })
                }
                TextField("", value: $percent, formatter: Self.percentFormatter)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 60)
                    .onSubmit {
                        apply()
                    }
                Text("%")
            }

            Toggle("Keep text at its original size", isOn: Binding(
                get: { keepsTextSize },
                set: { newValue in
                    keepsTextSize = newValue
                    apply()
                }
            ))
            .disabled(!WKWebView.supportsTextZoom)

            Divider()

            Button("Reset to Default") {
                percent = Double(WidgetScaling.identity.percent)
                keepsTextSize = WidgetScaling.identity.keepsTextSize
                apply()
            }
            .frame(maxWidth: .infinity)
        }
        .padding()
        .frame(width: 350)
        .onChange(of: widgetManager.scaling(for: appInfo)) { stored in
            // Another control, such as the corner handle, changed the scaling while this is open.
            percent = Double(stored.percent)
            keepsTextSize = stored.keepsTextSize
        }
    }

    private func apply() {
        let limited = min(max(percent, Self.percentRange.lowerBound), Self.percentRange.upperBound)
        let scaling = WidgetScaling(percent: Int(limited.rounded()), keepsTextSize: keepsTextSize)
        // Show the value that was stored: a whole percentage inside the allowed range.
        percent = Double(scaling.percent)
        widgetManager.setScaling(scaling, for: appInfo)
    }
}
