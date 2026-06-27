import Foundation
import XCTest
@testable import ClipSearchCore

final class StorageAuditTests: XCTestCase {
    /// Builds a minimal `.pmr`-like blob: each name as a UInt16-LE length prefix
    /// followed by ASCII bytes, wrapped in junk to mimic the surrounding binary.
    private func makePMR(names: [String], duplicated: Bool = true) -> Data {
        var data = Data([0xA9, 0x07, 0x00, 0x00, 0x08, 0x00]) // header-ish junk
        let emit: (String) -> Void = { name in
            let bytes = Array(name.utf8)
            data.append(UInt8(bytes.count & 0xFF))
            data.append(UInt8((bytes.count >> 8) & 0xFF))
            data.append(contentsOf: bytes)
            data.append(contentsOf: [0x06, 0x0A, 0x2B, 0x34]) // SMPTE key junk
        }
        for name in names {
            emit(name)
            if duplicated { emit(name) } // Avid lists each file twice.
        }
        return data
    }

    func testPMRParserRecoversNamesWithSpecialChars() {
        let names = ["++CENA58P1A01.E5210758366CA.mxf", "A042C015_2008239N_A03.mxf"]
        let data = makePMR(names: names)
        let result = PMRParser().parse(data: data)
        XCTAssertEqual(result.registeredFileNames, Set(names))
        XCTAssertEqual(result.rawReferenceCount, names.count * 2) // duplicated
    }

    func testAuditDetectsOrphansAndDangling() throws {
        let root = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("AuditTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let bucket = root
            .appendingPathComponent("Avid MediaFiles", isDirectory: true)
            .appendingPathComponent("MXF", isDirectory: true)
            .appendingPathComponent("1", isDirectory: true)
        try FileManager.default.createDirectory(at: bucket, withIntermediateDirectories: true)

        // On disk: clip_keep + clip_orphan. Index registers: clip_keep + clip_gone.
        try Data(repeating: 0xAB, count: 100).write(to: bucket.appendingPathComponent("clip_keep.mxf"))
        try Data(repeating: 0xCD, count: 500).write(to: bucket.appendingPathComponent("clip_orphan.mxf"))
        let pmr = makePMR(names: ["clip_keep.mxf", "clip_gone.mxf"])
        try pmr.write(to: bucket.appendingPathComponent("msmFMID.pmr"))

        let report = StorageAudit().audit(roots: [root])
        XCTAssertEqual(report.folders.count, 1)
        let folder = try XCTUnwrap(report.folders.first)

        XCTAssertTrue(folder.hasIndex)
        XCTAssertEqual(folder.orphans.map(\.fileName), ["clip_orphan.mxf"])
        XCTAssertEqual(folder.orphanBytes, 500)
        XCTAssertEqual(folder.danglingReferences, ["clip_gone.mxf"])
        XCTAssertEqual(folder.registeredCount, 1)
        XCTAssertEqual(report.reclaimableBytes, 500)
    }

    func testFolderWithoutIndexIsNotCondemned() throws {
        let root = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("AuditTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let bucket = root
            .appendingPathComponent("Avid MediaFiles", isDirectory: true)
            .appendingPathComponent("MXF", isDirectory: true)
            .appendingPathComponent("1", isDirectory: true)
        try FileManager.default.createDirectory(at: bucket, withIntermediateDirectories: true)
        try Data(repeating: 0x01, count: 10).write(to: bucket.appendingPathComponent("lonely.mxf"))

        let report = StorageAudit().audit(roots: [root])
        let folder = try XCTUnwrap(report.folders.first)
        XCTAssertFalse(folder.hasIndex)
        XCTAssertTrue(folder.orphans.isEmpty) // unverified, not orphaned
        XCTAssertEqual(report.totalOrphans, 0)
    }
}
