//
//  InstallLocationTests.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import XCTest
@testable import PHTV

final class InstallLocationTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("phtv-install-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: folder)
    }

    func testOnlyTheDiskImageAndTranslocatedCopiesAreTemporary() {
        func place(_ path: String, readOnly: Bool = false) -> PHTVInstallLocation {
            PHTVInstallLocation.resolve(bundlePath: path, isOnReadOnlyVolume: readOnly)
        }
        XCTAssertEqual(place("/Volumes/PHTV/PHTV.app", readOnly: true), .temporary)
        XCTAssertEqual(place("/private/var/folders/ab/cd/d/AppTranslocation/1234/d/PHTV.app", readOnly: true), .temporary)
        XCTAssertEqual(place("/Applications/PHTV.app", readOnly: false), .settled)
        XCTAssertEqual(place("/Users/an/Applications/PHTV.app"), .settled)
        // An external drive someone keeps apps on.
        XCTAssertEqual(place("/Volumes/Work/PHTV.app", readOnly: false), .settled)
    }

    func testCopyArrivesWithoutTheDownloadMark() throws {
        let source = try makeApp(in: "image", version: "3.7.22", marker: "new")
        let applications = try makeFolder("Applications")
        let target = applications.appendingPathComponent("PHTV.app", isDirectory: true)

        try PHTVInstaller.install(from: source, to: target)

        XCTAssertEqual(try marker(of: target), "new")
        XCTAssertFalse(isMarkedAsDownload(target))
        XCTAssertFalse(isMarkedAsDownload(target.appendingPathComponent("Contents/marker")))
        XCTAssertTrue(isMarkedAsDownload(source), "the download itself is left alone")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: applications.path), ["PHTV.app"])
    }

    func testOlderCopyIsReplaced() throws {
        let source = try makeApp(in: "image", version: "3.7.22", marker: "new")
        let target = try makeApp(in: "Applications", version: "3.7.9", marker: "old")

        XCTAssertFalse(PHTVInstaller.hasSameOrNewerCopy(at: target, than: source))
        try PHTVInstaller.install(from: source, to: target)
        XCTAssertEqual(try marker(of: target), "new")
    }

    func testSameOrNewerCopyIsKept() throws {
        let source = try makeApp(in: "image", version: "3.7.9", marker: "download")
        let newer = try makeApp(in: "Applications", version: "3.7.22", marker: "installed")
        XCTAssertTrue(PHTVInstaller.hasSameOrNewerCopy(at: newer, than: source))
        XCTAssertTrue(PHTVInstaller.hasSameOrNewerCopy(at: source, than: source))

        let other = try makeApp(in: "Other", version: "9.0", marker: "other", identifier: "com.example.other")
        XCTAssertFalse(PHTVInstaller.hasSameOrNewerCopy(at: other, than: source))
        XCTAssertFalse(PHTVInstaller.hasSameOrNewerCopy(at: folder.appendingPathComponent("none.app"), than: source))
    }

    func testFailedCopyLeavesTheInstalledOneAlone() throws {
        let target = try makeApp(in: "Applications", version: "3.7.9", marker: "old")
        XCTAssertThrowsError(try PHTVInstaller.install(from: folder.appendingPathComponent("gone.app"), to: target))
        XCTAssertEqual(try marker(of: target), "old")
        XCTAssertEqual(
            try FileManager.default.contentsOfDirectory(atPath: target.deletingLastPathComponent().path),
            ["PHTV.app"]
        )
    }

    // MARK: - Small apps

    private func makeFolder(_ name: String) throws -> URL {
        let url = folder.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func makeApp(
        in name: String,
        version: String,
        marker: String,
        identifier: String = "com.phamhungtien.phtv"
    ) throws -> URL {
        let app = try makeFolder(name).appendingPathComponent("PHTV.app", isDirectory: true)
        let contents = app.appendingPathComponent("Contents", isDirectory: true)
        try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
        let info = ["CFBundleIdentifier": identifier, "CFBundleShortVersionString": version]
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
            .write(to: contents.appendingPathComponent("Info.plist"))
        let markerFile = contents.appendingPathComponent("marker")
        try Data(marker.utf8).write(to: markerFile)
        for url in [app, markerFile] {
            let mark = Data("0083;00000000;Safari;".utf8)
            let result = mark.withUnsafeBytes { setxattr(url.path, "com.apple.quarantine", $0.baseAddress, $0.count, 0, 0) }
            XCTAssertEqual(result, 0)
        }
        return app
    }

    private func marker(of app: URL) throws -> String {
        try String(contentsOf: app.appendingPathComponent("Contents/marker"), encoding: .utf8)
    }

    private func isMarkedAsDownload(_ url: URL) -> Bool {
        getxattr(url.path, "com.apple.quarantine", nil, 0, 0, 0) >= 0
    }
}
