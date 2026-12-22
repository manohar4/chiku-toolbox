import XCTest
@testable import ChikuCore

final class CoreLogicTests: XCTestCase {

    // MARK: - renameName

    func testRenameNumberIsOneBased() {
        XCTAssertEqual(
            CoreLogic.renameName(pattern: "photo-{n}", index: 0, originalName: "IMG_0001.jpg"),
            "photo-1"
        )
        XCTAssertEqual(
            CoreLogic.renameName(pattern: "photo-{n}", index: 9, originalName: "IMG_0010.jpg"),
            "photo-10"
        )
    }

    func testRenameZeroPaddedNumber() {
        XCTAssertEqual(
            CoreLogic.renameName(pattern: "{n:03}", index: 0, originalName: "a.png"),
            "001"
        )
        XCTAssertEqual(
            CoreLogic.renameName(pattern: "trip-{n:03}", index: 41, originalName: "a.png"),
            "trip-042"
        )
        // Numbers wider than the pad width are not truncated.
        XCTAssertEqual(
            CoreLogic.renameName(pattern: "{n:02}", index: 999, originalName: "a.png"),
            "1000"
        )
    }

    func testRenameOriginalNameUsesBaseOnly() {
        XCTAssertEqual(
            CoreLogic.renameName(pattern: "{name}-copy", index: 0, originalName: "report.pdf"),
            "report-copy"
        )
        // Only the last extension is stripped.
        XCTAssertEqual(
            CoreLogic.renameName(pattern: "{name}", index: 0, originalName: "archive.tar.gz"),
            "archive.tar"
        )
        // No extension, and dotfiles, keep the whole name.
        XCTAssertEqual(
            CoreLogic.renameName(pattern: "{name}-{n}", index: 2, originalName: "README"),
            "README-3"
        )
        XCTAssertEqual(
            CoreLogic.renameName(pattern: "{name}", index: 0, originalName: ".gitignore"),
            ".gitignore"
        )
    }

    func testRenameCombinedAndRepeatedTokens() {
        XCTAssertEqual(
            CoreLogic.renameName(pattern: "{name}_{n:02}_{n}", index: 4, originalName: "beach.heic"),
            "beach_05_5"
        )
    }

    func testRenameLeavesUnknownAndUnclosedTokensAlone() {
        XCTAssertEqual(
            CoreLogic.renameName(pattern: "{date}-{n}", index: 0, originalName: "a.jpg"),
            "{date}-1"
        )
        XCTAssertEqual(
            CoreLogic.renameName(pattern: "photo-{n", index: 0, originalName: "a.jpg"),
            "photo-{n"
        )
        XCTAssertEqual(
            CoreLogic.renameName(pattern: "plain", index: 0, originalName: "a.jpg"),
            "plain"
        )
        XCTAssertEqual(
            CoreLogic.renameName(pattern: "", index: 0, originalName: "a.jpg"),
            ""
        )
    }

    // MARK: - parsePageRange

    func testParsePageRangeEmptyMeansAllPages() {
        XCTAssertEqual(CoreLogic.parsePageRange("", pageCount: 4), [0, 1, 2, 3])
        XCTAssertEqual(CoreLogic.parsePageRange("   ", pageCount: 2), [0, 1])
        XCTAssertEqual(CoreLogic.parsePageRange("", pageCount: 0), [])
    }

    func testParsePageRangeSingleAndRange() {
        XCTAssertEqual(CoreLogic.parsePageRange("3", pageCount: 10), [2])
        XCTAssertEqual(CoreLogic.parsePageRange("2-5", pageCount: 10), [1, 2, 3, 4])
        XCTAssertEqual(CoreLogic.parsePageRange("1-1", pageCount: 10), [0])
        XCTAssertEqual(CoreLogic.parsePageRange(" 2 - 4 ", pageCount: 10), [1, 2, 3])
        XCTAssertEqual(CoreLogic.parsePageRange("03", pageCount: 10), [2])
    }

    func testParsePageRangeCommaListIsSortedAndDeduplicated() {
        XCTAssertEqual(
            CoreLogic.parsePageRange("5,1,3-4,3", pageCount: 10),
            [0, 2, 3, 4]
        )
    }

    func testParsePageRangeInvalid() {
        for invalid in ["0", "11", "5-2", "2-11", "abc", "2-", "-3", "2-3-4",
                        "1,,2", "1,", "+3", "3.0", "2 - x"] {
            XCTAssertNil(
                CoreLogic.parsePageRange(invalid, pageCount: 10),
                "expected nil for \(invalid.debugDescription)"
            )
        }
        XCTAssertNil(CoreLogic.parsePageRange("1", pageCount: 0))
    }

    // MARK: - wifiQRPayload

    func testWiFiQRPayloadBasic() {
        XCTAssertEqual(
            CoreLogic.wifiQRPayload(ssid: "HomeNet", password: "secret123"),
            "WIFI:T:WPA;S:HomeNet;P:secret123;;"
        )
    }

    func testWiFiQRPayloadEscapesSpecialCharacters() {
        XCTAssertEqual(
            CoreLogic.wifiQRPayload(ssid: #"a;b,c:d"e\f"#, password: "p;w"),
            #"WIFI:T:WPA;S:a\;b\,c\:d\"e\\f;P:p\;w;;"#
        )
    }

    func testWiFiQRPayloadOpenNetwork() {
        XCTAssertEqual(
            CoreLogic.wifiQRPayload(ssid: "Cafe", password: ""),
            "WIFI:T:nopass;S:Cafe;;"
        )
    }

    // MARK: - xmlEscape

    func testXMLEscape() {
        XCTAssertEqual(CoreLogic.xmlEscape("plain text"), "plain text")
        XCTAssertEqual(
            CoreLogic.xmlEscape(#"<a href="x">&'y'</a>"#),
            "&lt;a href=&quot;x&quot;&gt;&amp;&apos;y&apos;&lt;/a&gt;"
        )
        // Already-escaped text gets its ampersand escaped again.
        XCTAssertEqual(CoreLogic.xmlEscape("&amp;"), "&amp;amp;")
        XCTAssertEqual(CoreLogic.xmlEscape(""), "")
    }

    // MARK: - duplicateGroups

    func testDuplicateGroups() {
        let hashes = [
            "/a/one.jpg": "aaa",
            "/b/two.jpg": "bbb",
            "/c/three.jpg": "aaa",
            "/d/four.jpg": "ccc",
            "/e/five.jpg": "bbb",
            "/f/six.jpg": "bbb",
        ]
        XCTAssertEqual(
            CoreLogic.duplicateGroups(hashes: hashes),
            [
                ["/a/one.jpg", "/c/three.jpg"],
                ["/b/two.jpg", "/e/five.jpg", "/f/six.jpg"],
            ]
        )
    }

    func testDuplicateGroupsEmptyAndNoDuplicates() {
        XCTAssertEqual(CoreLogic.duplicateGroups(hashes: [:]), [])
        XCTAssertEqual(
            CoreLogic.duplicateGroups(hashes: ["/a": "1", "/b": "2"]),
            []
        )
        // Unknown (empty) hashes never count as duplicates.
        XCTAssertEqual(
            CoreLogic.duplicateGroups(hashes: ["/a": "", "/b": ""]),
            []
        )
    }

    func testDuplicateGroupsDeterministicOrder() {
        // Group order follows the first path in each group, regardless of
        // dictionary iteration order.
        let hashes = ["/z": "1", "/y": "1", "/b": "2", "/a": "2"]
        XCTAssertEqual(
            CoreLogic.duplicateGroups(hashes: hashes),
            [["/a", "/b"], ["/y", "/z"]]
        )
    }

    // MARK: - humanBytes

    func testHumanBytes() {
        XCTAssertEqual(CoreLogic.humanBytes(Int64(0)), "0 B")
        XCTAssertEqual(CoreLogic.humanBytes(Int64(512)), "512 B")
        XCTAssertEqual(CoreLogic.humanBytes(Int64(999)), "999 B")
        XCTAssertEqual(CoreLogic.humanBytes(Int64(1_000)), "1.0 KB")
        XCTAssertEqual(CoreLogic.humanBytes(Int64(1_500)), "1.5 KB")
        XCTAssertEqual(CoreLogic.humanBytes(Int64(2_300_000)), "2.3 MB")
        XCTAssertEqual(CoreLogic.humanBytes(Int64(5_400_000_000)), "5.4 GB")
        XCTAssertEqual(CoreLogic.humanBytes(Int64(1_000_000_000_000)), "1.0 TB")
    }

    func testHumanBytesRoundingAndNegative() {
        // 999_950 B would round to 1000.0 KB, so it promotes to MB.
        XCTAssertEqual(CoreLogic.humanBytes(Int64(999_950)), "1.0 MB")
        XCTAssertEqual(CoreLogic.humanBytes(Int64(-1_500)), "-1.5 KB")
        XCTAssertEqual(CoreLogic.humanBytes(Int(2_048)), "2.0 KB")
    }
}
