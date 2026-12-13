//
//  ToolkitReleaseTests.swift
//  WidgetPortingAPP
//
//  Created by Niko on 13.12.26.
//

import Foundation

@main
struct ToolkitReleaseTests {
    static func main() throws {
        func expect(_ tag: String, _ expected: String?, draft: Bool = false, prerelease: Bool = false) throws {
            let data = Data(#"{"tag_name":"\#(tag)","draft":\#(draft),"prerelease":\#(prerelease)}"#.utf8)
            let release = try JSONDecoder().decode(ToolkitRelease.self, from: data)
            let result = try release.newerVersion(than: "1.9.9")
            precondition(result == expected, "Unexpected update result for \(tag)")
        }

        try expect("v1.9.9", nil)
        try expect("v1.9.8", nil)
        try expect("v1.9.10", "1.9.10")
        try expect("v1.10.0", "1.10.0")
        try expect("v2.0.0", "2.0.0")
        try expect("nightly", nil)
        try expect("v2.0.0", nil, draft: true)
        try expect("v2.0.0-beta", nil, prerelease: true)
        for tag in ["v2.0", "v2.0.0-beta", "v2..1", "v2.01.0", "2.0.0", "v2.0.0/other"] {
            do {
                try expect(tag, nil)
                fatalError("Accepted invalid tag \(tag)")
            } catch URLError.cannotParseResponse {}
        }
    }
}
