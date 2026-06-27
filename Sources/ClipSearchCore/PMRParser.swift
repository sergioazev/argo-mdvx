import Foundation

/// Parses Avid `msmFMID.pmr` index files to recover the set of media files the
/// Avid database actually registers in a given `Avid MediaFiles/MXF/<n>` folder.
///
/// Format notes (validated against real MIKE_01 volumes, Avid Media Composer):
/// - The `.pmr` is a proprietary binary index. Media file names are stored as
///   length-prefixed ASCII strings: a little-endian UInt16 byte count followed
///   by that many raw bytes.
/// - File-name charset is wider than it looks: besides alphanumerics and `_`,
///   names contain `+`, `-`, and `.` (e.g. `++CENA58P1A01.E5210758366CA.mxf`).
///   Reading by explicit length — never by charset matching — avoids truncating
///   names at the first `.`.
/// - Each registered media file appears twice (source MOB + file MOB), so the
///   recovered list must be de-duplicated.
///
/// This parser intentionally does not decode the full record structure. For
/// orphan/dangling detection we only need the *set* of registered file names,
/// which the length-prefixed walk recovers exactly (237/237 match on a clean
/// folder, zero false positives).
public struct PMRParser {
    public struct ParseResult: Sendable {
        /// Distinct media file names the `.pmr` registers (e.g. `clip.A01.mxf`).
        public let registeredFileNames: Set<String>
        /// Total length-prefixed `.mxf` strings read before de-duplication.
        public let rawReferenceCount: Int

        public init(registeredFileNames: Set<String>, rawReferenceCount: Int) {
            self.registeredFileNames = registeredFileNames
            self.rawReferenceCount = rawReferenceCount
        }
    }

    /// Media file extensions Avid registers in `.pmr` indexes.
    private static let mediaSuffixes = [".mxf", ".omf"]

    /// Plausible bounds for a length-prefixed name. Avid media names are short;
    /// anything beyond this is almost certainly a misaligned read, not a name.
    private static let minNameLength = 5      // shortest sensible "x.mxf"
    private static let maxNameLength = 255

    public init() {}

    public func parse(fileURL: URL) throws -> ParseResult {
        let data = try Data(contentsOf: fileURL, options: .mappedIfSafe)
        return parse(data: data)
    }

    public func parse(data: Data) -> ParseResult {
        var names = Set<String>()
        var rawCount = 0
        let bytes = [UInt8](data)
        let count = bytes.count
        guard count >= 3 else {
            return ParseResult(registeredFileNames: names, rawReferenceCount: 0)
        }

        // Walk every offset and attempt a length-prefixed ASCII read. A valid
        // hit advances past the consumed string; a miss advances one byte. This
        // is O(n) and robust to the surrounding binary structure shifting.
        var i = 0
        while i + 2 <= count {
            let length = Int(bytes[i]) | (Int(bytes[i + 1]) << 8)
            guard length >= Self.minNameLength, length <= Self.maxNameLength,
                  i + 2 + length <= count else {
                i += 1
                continue
            }
            let start = i + 2
            let slice = bytes[start ..< start + length]
            guard let name = asciiMediaName(from: slice) else {
                i += 1
                continue
            }
            names.insert(name)
            rawCount += 1
            i = start + length
        }

        return ParseResult(registeredFileNames: names, rawReferenceCount: rawCount)
    }

    /// Returns the string if `slice` is printable ASCII ending in a known media
    /// suffix, otherwise nil. Rejects embedded control bytes so we don't accept
    /// a misaligned read that happens to end in ".mxf".
    private func asciiMediaName(from slice: ArraySlice<UInt8>) -> String? {
        for byte in slice {
            // Printable ASCII range; reject control chars and high bytes.
            guard byte >= 0x20, byte <= 0x7E else { return nil }
        }
        guard let name = String(bytes: slice, encoding: .ascii) else { return nil }
        let lower = name.lowercased()
        guard Self.mediaSuffixes.contains(where: { lower.hasSuffix($0) }) else { return nil }
        return name
    }
}
