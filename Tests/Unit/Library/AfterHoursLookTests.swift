import Foundation
import XCTest
@testable import WallpaperMachine

final class AfterHoursLookTests: XCTestCase {
    func testBundledLooksInstallExactlyOnceAndPreserveRemovedLook() throws {
        let files = FileManager.default
        let library = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try files.createDirectory(at: library, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: library) }

        for look in AfterHoursLook.allCases {
            try look.install(into: library)
            let installed = library.appendingPathComponent(look.id)
            let manifest = try JSONSerialization.jsonObject(with: Data(contentsOf: installed.appendingPathComponent("project.json"))) as? [String: Any]
            XCTAssertEqual(manifest?["title"] as? String, look.title)
            XCTAssertTrue(files.fileExists(atPath: installed.appendingPathComponent("loop.mp4").path))
            XCTAssertTrue(files.fileExists(atPath: installed.appendingPathComponent("preview.jpg").path))
            try files.removeItem(at: installed)
            try look.install(into: library)
            XCTAssertFalse(files.fileExists(atPath: installed.path))
        }
    }
}
