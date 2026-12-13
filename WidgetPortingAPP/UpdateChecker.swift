//
//  UpdateChecker.swift
//  WidgetPortingAPP
//
//  Created by Niko on 13.12.26.
//

import SwiftUI

@MainActor
final class UpdateChecker: ObservableObject {
    static let shared = UpdateChecker()
    @Published private(set) var checking = false
    @Published private(set) var available: String?
    @Published var automatic = UserDefaults.standard.object(forKey: "automaticUpdateChecks") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(automatic, forKey: "automaticUpdateChecks")
            if automatic { Task { await check() } }
        }
    }
    @AppStorage("lastUpdateCheck") private var lastCheck = 0.0
    @AppStorage("lastAvailableVersion") private var cached = ""
    @AppStorage("dismissedUpdate") private var dismissed = ""

    func check(manual: Bool = false) async {
        guard !checking, manual || automatic else { return }
        let elapsed = Date().timeIntervalSince1970 - lastCheck
        if !manual, elapsed >= 0, elapsed < 86400 {
            // Keep the notice across launches until dismissed or installed.
            if !cached.isEmpty, cached != dismissed,
               (try? ToolkitRelease.isNewer(cached, than: ToolkitRelease.installed)) == true {
                available = cached
            }
            return
        }
        checking = true
        lastCheck = Date().timeIntervalSince1970
        defer { checking = false }
        do {
            let version = try await ToolkitRelease.check()
            cached = version ?? ""
            available = version == dismissed ? nil : version
            if manual {
                let current = ToolkitRelease.installed
                if let version {
                    show("Version \(version) is available", "You have Widget Porting Toolkit \(current).", version: version)
                } else {
                    show("No updates available", "You have Widget Porting Toolkit \(current).")
                }
            }
        } catch {
            if manual { show("Couldn’t check for updates", error.localizedDescription) }
        }
    }

    func dismiss() {
        dismissed = available ?? ""
        available = nil
    }

    private func show(_ title: String, _ detail: String, version: String? = nil) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = detail
        if version != nil { alert.addButton(withTitle: "View Release…") }
        alert.addButton(withTitle: version == nil ? "OK" : "Later")
        if alert.runModal() == .alertFirstButtonReturn, let version {
            NSWorkspace.shared.open(ToolkitRelease.releases.appendingPathComponent("tag/v" + version))
        }
    }
}

struct UpdateNotice: View {
    @ObservedObject private var updates = UpdateChecker.shared

    var body: some View {
        if let version = updates.available {
            HStack {
                Image(systemName: "arrow.down.circle.fill").foregroundColor(.accentColor)
                Text("Version \(version) is available")
                Spacer()
                Link("View Release…", destination: ToolkitRelease.releases.appendingPathComponent("tag/v" + version))
                Button(action: updates.dismiss) { Image(systemName: "xmark") }
                    .buttonStyle(.plain)
                    .help("Dismiss this version")
                    .accessibilityLabel("Dismiss this version")
            }
            .padding(12)
            .background(Color.accentColor.opacity(0.1))
        }
    }
}
