import Foundation
import Testing
@testable import DevDockReadKit

@Suite("NoteChecklistParser Characterization Tests")
struct NoteChecklistParserTests {
    @Test("Parses mixed plain text and checklist blocks preserving line indices")
    func testParseBlocks() {
        let content = """
        Header line
        - [ ] First task
        - [x] Second task
        - [X] Third task

        Trailing paragraph
        """
        let blocks = NoteChecklistParser.parseBlocks(from: content)
        #expect(blocks.count == 5)
        #expect(blocks[0] == .plainText(startLineIndex: 0, text: "Header line"))
        #expect(blocks[1] == .checklist(lineIndex: 1, isChecked: false, label: "First task"))
        #expect(blocks[2] == .checklist(lineIndex: 2, isChecked: true, label: "Second task"))
        #expect(blocks[3] == .checklist(lineIndex: 3, isChecked: true, label: "Third task"))
        #expect(blocks[4] == .plainText(startLineIndex: 4, text: "Trailing paragraph"))
    }

    @Test("Handles indented items with spaces and tabs")
    func testIndentedItems() {
        let content = "  - [ ] Two spaces\n\t- [X] Tabbed done"
        let blocks = NoteChecklistParser.parseBlocks(from: content)
        #expect(blocks == [
            .checklist(lineIndex: 0, isChecked: false, label: "Two spaces"),
            .checklist(lineIndex: 1, isChecked: true, label: "Tabbed done")
        ])

        let toggled0 = NoteChecklistParser.togglingChecklistLine(at: 0, in: content)
        #expect(toggled0 == "  - [x] Two spaces\n\t- [X] Tabbed done")

        let toggled1 = NoteChecklistParser.togglingChecklistLine(at: 1, in: content)
        #expect(toggled1 == "  - [ ] Two spaces\n\t- [ ] Tabbed done")
    }

    @Test("Handles empty checklist items")
    func testEmptyChecklistItems() {
        let content = "- [ ]\n- [x]\n- [X]"
        let blocks = NoteChecklistParser.parseBlocks(from: content)
        #expect(blocks == [
            .checklist(lineIndex: 0, isChecked: false, label: ""),
            .checklist(lineIndex: 1, isChecked: true, label: ""),
            .checklist(lineIndex: 2, isChecked: true, label: "")
        ])
        #expect(NoteChecklistParser.togglingChecklistLine(at: 0, in: content) == "- [x]\n- [x]\n- [X]")
        #expect(NoteChecklistParser.togglingChecklistLine(at: 2, in: content) == "- [ ]\n- [x]\n- [ ]")
    }

    @Test("Pins current CRLF behavior for parseBlocks and clean text for parseChecklistItems")
    func testCRLFBehavior() {
        let content = "Title\r\n- [ ] Task with CR\r\n- [x] Done with CR\r\n- [ ]"
        let blocks = NoteChecklistParser.parseBlocks(from: content)
        // Current app NoteParser splits on "\n" only, leaving trailing "\r" in block labels.
        #expect(blocks.count == 4)
        #expect(blocks[1] == .checklist(lineIndex: 1, isChecked: false, label: "Task with CR\r"))
        #expect(blocks[2] == .checklist(lineIndex: 2, isChecked: true, label: "Done with CR\r"))
        #expect(blocks[3] == .checklist(lineIndex: 3, isChecked: false, label: ""))

        // MCP-facing parseChecklistItems strips trailing "\r" from item text.
        let items = NoteChecklistParser.parseChecklistItems(in: content)
        #expect(items.count == 3)
        #expect(items[0].text == "Task with CR")
        #expect(items[1].text == "Done with CR")
        #expect(items[2].text == "")

        // CRLF empty item ("- [ ]\r") does not match exact "- [ ]" (pinned behavior).
        #expect(NoteChecklistParser.parseBlocks(from: "- [ ]\r\nnext") == [
            .plainText(startLineIndex: 0, text: "- [ ]\r\nnext")
        ])
    }

    @Test("Toggles checklist lines and ignores out-of-range or non-checklist lines")
    func testToggleEdgeCases() {
        let content = "Intro\n- [ ] Alpha\n- [X] Beta"
        #expect(NoteChecklistParser.togglingChecklistLine(at: 0, in: content) == nil)
        #expect(NoteChecklistParser.togglingChecklistLine(at: 99, in: content) == nil)
        #expect(NoteChecklistParser.togglingChecklistLine(at: -1, in: content) == nil)
        #expect(NoteChecklistParser.togglingChecklistLine(at: 1, in: content) == "Intro\n- [x] Alpha\n- [X] Beta")
        #expect(NoteChecklistParser.togglingChecklistLine(at: 2, in: content) == "Intro\n- [ ] Alpha\n- [ ] Beta")
    }

    @Test("Computes checklist progress and returns nil when no checklist exists")
    func testChecklistProgress() {
        #expect(NoteChecklistParser.checklistProgress(in: "Just plain text") == nil)
        let progress = NoteChecklistParser.checklistProgress(in: "- [ ] a\n- [x] b\n- [X] c")
        #expect(progress?.completed == 2)
        #expect(progress?.total == 3)
    }

    @Test("Parses tags stripping hashes, trimming, and deduplicating case-insensitively")
    func testParseTags() {
        let tags = NoteChecklistParser.parseTags(from: " #Release , ##iOS, release,  , backend ")
        #expect(tags == ["Release", "iOS", "backend"])
    }

    @Test("SHA-256 hex matches known vectors and checklist IDs are stable")
    func testChecklistIDStability() {
        // Known FIPS 180-4 SHA-256 vectors (empty, single-block, and multi-block > 64 bytes)
        #expect(NoteChecklistParser.sha256Hex(Data("".utf8)) == "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
        #expect(NoteChecklistParser.sha256Hex(Data("abc".utf8)) == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        // FIPS 180-4 896-bit (two-block) vector
        let twoBlock = "abcdefghbcdefghicdefghijdefghijkefghijklfghijklmghijklmnhijklmnoijklmnopjklmnopqklmnopqrlmnopqrsmnopqrstnopqrstu"
        #expect(NoteChecklistParser.sha256Hex(Data(twoBlock.utf8)) == "cf5b16a778af8380036ce59e7b0492370b249b11e8f07a51afac45037afee9d1")
        // Boundary 56-byte input (triggers extra padding block)
        let boundary56 = "abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"
        #expect(NoteChecklistParser.sha256Hex(Data(boundary56.utf8)) == "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1")

        let content = "Intro\n- [ ] Ship v1.2\n- [x] Write docs"
        let first = NoteChecklistParser.parseChecklistItems(in: content)
        let toggled = NoteChecklistParser.togglingChecklistLine(at: 1, in: content) ?? content
        let second = NoteChecklistParser.parseChecklistItems(in: toggled)

        // ID depends only on line index and item text, so toggling keeps the ID identical.
        #expect(first[0].id == second[0].id)
        #expect(first[0].id.hasPrefix("1:"))
        #expect(first[0].id.count == 10) // "1:" + 8 hex chars
        #expect(first[0].done == false)
        #expect(second[0].done == true)

        // Filtering includeDone=false omits completed items.
        let openOnly = NoteChecklistParser.parseChecklistItems(in: content, includeDone: false)
        #expect(openOnly.count == 1)
        #expect(openOnly[0].text == "Ship v1.2")
    }

    @Test("settingChecklistItem sets explicit done state and rejects stale/invalid IDs")
    func testSettingChecklistItem() {
        let content = "Header\n- [ ] Build app\n- [X] Tag release"
        let items = NoteChecklistParser.parseChecklistItems(in: content)
        let firstID = items[0].id
        let secondID = items[1].id

        // Mark first item done
        let r1 = NoteChecklistParser.settingChecklistItem(id: firstID, done: true, in: content)
        #expect(r1 == .updated(content: "Header\n- [x] Build app\n- [X] Tag release", text: "Build app", done: true))

        // Idempotent when already done
        if case .updated(let c1, _, _) = r1 {
            let r2 = NoteChecklistParser.settingChecklistItem(id: firstID, done: true, in: c1)
            #expect(r2 == .updated(content: c1, text: "Build app", done: true))
        }

        // Uncheck uppercase [X] item
        let r3 = NoteChecklistParser.settingChecklistItem(id: secondID, done: false, in: content)
        #expect(r3 == .updated(content: "Header\n- [ ] Build app\n- [ ] Tag release", text: "Tag release", done: false))

        // Stale hash rejected when line text changed
        #expect(NoteChecklistParser.settingChecklistItem(id: firstID, done: true, in: "Header\n- [ ] Build app v2\n- [X] Tag release") == .staleItem)

        // Non-checklist line rejected
        #expect(NoteChecklistParser.settingChecklistItem(id: "0:00000000", done: true, in: content) == .lineNotChecklist)

        // Malformed IDs rejected
        #expect(NoteChecklistParser.settingChecklistItem(id: "bad-id", done: true, in: content) == .invalidItemID)
        #expect(NoteChecklistParser.settingChecklistItem(id: "1:ZZZZZZZZ", done: true, in: content) == .invalidItemID)
        #expect(NoteChecklistParser.settingChecklistItem(id: "-1:12345678", done: true, in: content) == .invalidItemID)
    }
}
