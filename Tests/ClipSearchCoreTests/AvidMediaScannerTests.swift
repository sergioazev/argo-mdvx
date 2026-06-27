import Foundation
import XCTest
@testable import ClipSearchCore

final class AvidMediaScannerTests: XCTestCase {
    func testScannerFindsAvidMediaFiles() throws {
        let tempRoot = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("ARGOClipSearchTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let mediaDir = tempRoot
            .appendingPathComponent("Avid MediaFiles", isDirectory: true)
            .appendingPathComponent("MXF", isDirectory: true)
            .appendingPathComponent("1", isDirectory: true)
        try FileManager.default.createDirectory(at: mediaDir, withIntermediateDirectories: true)
        let mediaFile = mediaDir.appendingPathComponent("clip01.mxf")
        let databaseFile = mediaDir.appendingPathComponent("msmMMOB.mdb")
        try Data([0, 1, 2]).write(to: mediaFile)
        try Data([3, 4]).write(to: databaseFile)

        let result = try AvidMediaScanner().scan(roots: [tempRoot])

        XCTAssertEqual(result.records.count, 2)
        XCTAssertTrue(result.records.contains { $0.kind == .mxf && $0.flags.contains(.managedAvidMedia) })
        XCTAssertTrue(result.records.contains { $0.kind == .avidDatabase && $0.flags.contains(.databaseSidecar) })
    }

    func testCSVExporterEscapesFields() {
        let record = MediaRecord(
            path: "/tmp/Avid MediaFiles/MXF/1/a,b.mxf",
            fileName: "a,b.mxf",
            folder: "/tmp/Avid MediaFiles/MXF/1",
            kind: .mxf,
            sizeBytes: 10,
            modifiedAt: nil,
            avidLocation: .avidMediaFiles,
            flags: [.managedAvidMedia]
        )

        let csv = CSVExporter.makeCSV(records: [record])

        XCTAssertTrue(csv.contains("\"a,b.mxf\""))
        XCTAssertTrue(csv.contains("\"/tmp/Avid MediaFiles/MXF/1/a,b.mxf\""))
    }
}
