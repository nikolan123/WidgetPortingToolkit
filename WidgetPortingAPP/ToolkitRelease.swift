//
//  ToolkitRelease.swift
//  WidgetPortingAPP
//
//  Created by Niko on 13.12.26.
//

import Foundation

struct ToolkitRelease: Decodable {
    let tag_name: String
    let draft: Bool
    let prerelease: Bool

    static let installed = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Unknown"
    static let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "Unknown"
    static let releases = URL(string: "https://github.com/nikolan123/WidgetPortingToolkit/releases")!

    // Only stable vMAJOR.MINOR.PATCH tags participate in update checks.
    func newerVersion(than installed: String) throws -> String? {
        guard !draft, !prerelease, tag_name != "nightly" else { return nil }
        guard tag_name.hasPrefix("v") else { throw URLError(.cannotParseResponse) }
        let version = String(tag_name.dropFirst())
        return try Self.isNewer(version, than: installed) ? version : nil
    }

    static func isNewer(_ version: String, than installed: String) throws -> Bool {
        guard let remote = components(version), let local = components(installed) else {
            throw URLError(.cannotParseResponse)
        }
        return local.lexicographicallyPrecedes(remote)
    }

    private static func components(_ version: String) -> [Int]? {
        let parts = version.split(separator: ".", omittingEmptySubsequences: false)
        let numbers = parts.compactMap { Int($0) }
        guard parts.count == 3, numbers.count == 3,
              numbers.allSatisfy({ $0 >= 0 }),
              numbers.map(String.init).joined(separator: ".") == version else { return nil }
        return numbers
    }

    static func check() async throws -> String? {
        let url = URL(string: "https://api.github.com/repos/nikolan123/WidgetPortingToolkit/releases/latest")!
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("WidgetPortingToolkit", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(Self.self, from: data).newerVersion(than: installed)
    }
}
