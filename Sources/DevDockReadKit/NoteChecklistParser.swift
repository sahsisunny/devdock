import Foundation

public enum NoteContentBlock: Identifiable, Sendable, Equatable {
    case plainText(startLineIndex: Int, text: String)
    case checklist(lineIndex: Int, isChecked: Bool, label: String)

    public var id: String {
        switch self {
        case .plainText(let startLineIndex, _):
            return "text-\(startLineIndex)"
        case .checklist(let lineIndex, _, _):
            return "check-\(lineIndex)"
        }
    }
}

public struct ParsedChecklistItem: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let line: Int
    public let text: String
    public let done: Bool

    public init(id: String, line: Int, text: String, done: Bool) {
        self.id = id
        self.line = line
        self.text = text
        self.done = done
    }
}

public enum NoteChecklistParser {
    private struct ChecklistMatch {
        let leadingWhitespace: String
        let isChecked: Bool
        let label: String
    }

    public static func parseTags(from input: String) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for rawPart in input.split(separator: ",") {
            var cleaned = rawPart.trimmingCharacters(in: .whitespacesAndNewlines)
            while cleaned.hasPrefix("#") {
                cleaned.removeFirst()
            }
            cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
            let key = cleaned.lowercased()
            if !cleaned.isEmpty, !seen.contains(key) {
                seen.insert(key)
                result.append(cleaned)
            }
        }
        return result
    }

    public static func checklistProgress(in content: String) -> (completed: Int, total: Int)? {
        let lines = content.components(separatedBy: "\n")
        var total = 0
        var completed = 0
        for line in lines {
            if let match = matchChecklistLine(line) {
                total += 1
                if match.isChecked {
                    completed += 1
                }
            }
        }
        return total > 0 ? (completed, total) : nil
    }

    public static func parseBlocks(from content: String) -> [NoteContentBlock] {
        let lines = content.components(separatedBy: "\n")
        var blocks: [NoteContentBlock] = []
        var plainBuffer: [String] = []
        var plainStartIndex = 0

        func flushPlainBuffer() {
            guard !plainBuffer.isEmpty else { return }
            let joined = plainBuffer.joined(separator: "\n")
                .trimmingCharacters(in: .newlines)
            if !joined.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                blocks.append(.plainText(startLineIndex: plainStartIndex, text: joined))
            }
            plainBuffer.removeAll()
        }

        for (index, line) in lines.enumerated() {
            if let match = matchChecklistLine(line) {
                flushPlainBuffer()
                blocks.append(.checklist(lineIndex: index, isChecked: match.isChecked, label: match.label))
            } else {
                if plainBuffer.isEmpty {
                    plainStartIndex = index
                }
                plainBuffer.append(line)
            }
        }
        flushPlainBuffer()
        return blocks
    }

    public static func togglingChecklistLine(at lineIndex: Int, in content: String) -> String? {
        var lines = content.components(separatedBy: "\n")
        guard lines.indices.contains(lineIndex),
              let match = matchChecklistLine(lines[lineIndex]) else {
            return nil
        }
        let marker = match.isChecked ? "- [ ]" : "- [x]"
        if match.label.isEmpty {
            lines[lineIndex] = "\(match.leadingWhitespace)\(marker)"
        } else {
            lines[lineIndex] = "\(match.leadingWhitespace)\(marker) \(match.label)"
        }
        return lines.joined(separator: "\n")
    }

    /// Parses checklist items with stable IDs: `"<zero-based line index>:<first 8 hex chars of SHA-256 of text>"`.
    public static func parseChecklistItems(in content: String, includeDone: Bool = true) -> [ParsedChecklistItem] {
        let lines = content.components(separatedBy: "\n")
        var items: [ParsedChecklistItem] = []
        for (index, line) in lines.enumerated() {
            guard let match = matchChecklistLine(line) else { continue }
            if !includeDone && match.isChecked { continue }
            let text = match.label.hasSuffix("\r") ? String(match.label.dropLast()) : match.label
            let id = makeChecklistItemID(line: index, text: text)
            items.append(ParsedChecklistItem(id: id, line: index, text: text, done: match.isChecked))
        }
        return items
    }

    public static func makeChecklistItemID(line: Int, text: String) -> String {
        let digest = sha256Hex(Data(text.utf8))
        return "\(line):\(digest.prefix(8))"
    }

    public enum ChecklistUpdateResult: Equatable, Sendable {
        case updated(content: String, text: String, done: Bool)
        case invalidItemID
        case lineNotChecklist
        case staleItem
    }

    /// Sets a checklist item identified by `"<line>:<sha256_prefix8>"` to an explicit `done` state.
    /// Rejects stale edits when the line content no longer hashes to the provided prefix.
    public static func settingChecklistItem(id itemID: String, done: Bool, in content: String) -> ChecklistUpdateResult {
        let parts = itemID.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2,
              let lineIndex = Int(parts[0]),
              lineIndex >= 0 else {
            return .invalidItemID
        }
        let expectedHash = String(parts[1]).lowercased()
        guard expectedHash.count == 8,
              expectedHash.allSatisfy({ ("0"..."9").contains($0) || ("a"..."f").contains($0) }) else {
            return .invalidItemID
        }

        var lines = content.components(separatedBy: "\n")
        guard lines.indices.contains(lineIndex),
              let match = matchChecklistLine(lines[lineIndex]) else {
            return .lineNotChecklist
        }

        let hasTrailingCR = match.label.hasSuffix("\r")
        let cleanText = hasTrailingCR ? String(match.label.dropLast()) : match.label
        let actualHash = String(sha256Hex(Data(cleanText.utf8)).prefix(8))
        guard actualHash == expectedHash else {
            return .staleItem
        }

        let marker = done ? "- [x]" : "- [ ]"
        let suffixCR = hasTrailingCR ? "\r" : ""
        if cleanText.isEmpty {
            lines[lineIndex] = "\(match.leadingWhitespace)\(marker)\(suffixCR)"
        } else {
            lines[lineIndex] = "\(match.leadingWhitespace)\(marker) \(cleanText)\(suffixCR)"
        }
        return .updated(content: lines.joined(separator: "\n"), text: cleanText, done: done)
    }

    private static func matchChecklistLine(_ line: String) -> ChecklistMatch? {
        let leadingWhitespace = String(line.prefix { $0 == " " || $0 == "\t" })
        let trimmed = String(line.dropFirst(leadingWhitespace.count))

        if trimmed.hasPrefix("- [ ] ") {
            return ChecklistMatch(
                leadingWhitespace: leadingWhitespace,
                isChecked: false,
                label: String(trimmed.dropFirst(6))
            )
        }
        if trimmed.hasPrefix("- [x] ") || trimmed.hasPrefix("- [X] ") {
            return ChecklistMatch(
                leadingWhitespace: leadingWhitespace,
                isChecked: true,
                label: String(trimmed.dropFirst(6))
            )
        }
        if trimmed == "- [ ]" {
            return ChecklistMatch(leadingWhitespace: leadingWhitespace, isChecked: false, label: "")
        }
        if trimmed == "- [x]" || trimmed == "- [X]" {
            return ChecklistMatch(leadingWhitespace: leadingWhitespace, isChecked: true, label: "")
        }
        return nil
    }

    /// Minimal pure-Swift FIPS 180-4 SHA-256 returning lowercase hex string.
    /// Avoids linking CryptoKit/Security in DevDockReadKit.
    static func sha256Hex(_ data: Data) -> String {
        let k: [UInt32] = [
            0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
            0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
            0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
            0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
            0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
            0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
            0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
            0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
        ]

        var h0: UInt32 = 0x6a09e667
        var h1: UInt32 = 0xbb67ae85
        var h2: UInt32 = 0x3c6ef372
        var h3: UInt32 = 0xa54ff53a
        var h4: UInt32 = 0x510e527f
        var h5: UInt32 = 0x9b05688c
        var h6: UInt32 = 0x1f83d9ab
        var h7: UInt32 = 0x5be0cd19

        var bytes = [UInt8](data)
        let bitLength = UInt64(bytes.count) * 8
        bytes.append(0x80)
        while (bytes.count % 64) != 56 {
            bytes.append(0)
        }
        for shift in stride(from: 56, through: 0, by: -8) {
            bytes.append(UInt8((bitLength >> shift) & 0xff))
        }

        func rotr(_ x: UInt32, _ n: UInt32) -> UInt32 {
            (x >> n) | (x << (32 - n))
        }

        var w = [UInt32](repeating: 0, count: 64)
        for chunkStart in stride(from: 0, to: bytes.count, by: 64) {
            for i in 0..<16 {
                let b = chunkStart + i * 4
                w[i] = (UInt32(bytes[b]) << 24)
                    | (UInt32(bytes[b + 1]) << 16)
                    | (UInt32(bytes[b + 2]) << 8)
                    | UInt32(bytes[b + 3])
            }
            for i in 16..<64 {
                let s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3)
                let s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10)
                w[i] = w[i - 16] &+ s0 &+ w[i - 7] &+ s1
            }

            var a = h0, b = h1, c = h2, d = h3
            var e = h4, f = h5, g = h6, h = h7

            for i in 0..<64 {
                let S1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)
                let ch = (e & f) ^ ((~e) & g)
                let temp1 = h &+ S1 &+ ch &+ k[i] &+ w[i]
                let S0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)
                let maj = (a & b) ^ (a & c) ^ (b & c)
                let temp2 = S0 &+ maj

                h = g
                g = f
                f = e
                e = d &+ temp1
                d = c
                c = b
                b = a
                a = temp1 &+ temp2
            }

            h0 = h0 &+ a
            h1 = h1 &+ b
            h2 = h2 &+ c
            h3 = h3 &+ d
            h4 = h4 &+ e
            h5 = h5 &+ f
            h6 = h6 &+ g
            h7 = h7 &+ h
        }

        return [h0, h1, h2, h3, h4, h5, h6, h7]
            .map { String(format: "%08x", $0) }
            .joined()
    }
}
