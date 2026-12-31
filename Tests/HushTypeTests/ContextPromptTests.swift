import Foundation
import XCTest
@testable import HushType

final class ContextPromptTests: XCTestCase {

    private var temporaryDirectoryURL: URL!
    private var contextURL: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()

        temporaryDirectoryURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("Lamitype-ContextPromptTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(
            at: temporaryDirectoryURL,
            withIntermediateDirectories: true
        )
        contextURL = temporaryDirectoryURL.appendingPathComponent("asr_context.txt")
        AsrContext.setAsrContextFileURLForTesting(contextURL)
    }

    override func tearDownWithError() throws {
        AsrContext.setAsrContextFileURLForTesting(nil)
        if let temporaryDirectoryURL {
            try? FileManager.default.removeItem(at: temporaryDirectoryURL)
        }
        try super.tearDownWithError()
    }

    func testMissingFileReturnsNilAndDoesNotCreateFile() {
        XCTAssertNil(AsrContext.current())
        XCTAssertFalse(FileManager.default.fileExists(atPath: contextURL.path))
    }

    func testCommentsAndBlankLinesAreDroppedAndLinesJoined() throws {
        try writeContext(
            """
            # 這段是註解
              晉八
            金巴

            # 行尾註解
            """
        )

        XCTAssertEqual(AsrContext.current(), "晉八\n金巴")
    }

    func testCommentOnlyFileReturnsNil() throws {
        try writeContext("# 只有註解\n   \n# 還是註解\n")

        XCTAssertNil(AsrContext.current())
    }

    func testReloadsAfterFileContentAndModificationDateChange() throws {
        let initialModificationDate = Date(timeIntervalSince1970: 1_700_000_000)
        try writeContext("first\n", modificationDate: initialModificationDate)
        XCTAssertEqual(AsrContext.current(), "first")

        try writeContext(
            "second\n",
            modificationDate: initialModificationDate.addingTimeInterval(5)
        )
        XCTAssertEqual(AsrContext.current(), "second")
    }

    func testFileDeletionClearsCachedPrompt() throws {
        try writeContext("晉八\n")
        XCTAssertEqual(AsrContext.current(), "晉八")

        try FileManager.default.removeItem(at: contextURL)
        XCTAssertNil(AsrContext.current())
    }

    func testTruncatesAtFiveHundredCharacters() throws {
        let longContext = String(repeating: "字", count: AsrContext.maximumCharacterCount + 40)
        try writeContext(longContext)

        let loaded = try XCTUnwrap(AsrContext.current())
        XCTAssertEqual(loaded.count, AsrContext.maximumCharacterCount)
        XCTAssertEqual(loaded, String(longContext.prefix(AsrContext.maximumCharacterCount)))
    }

    func testExactlyFiveHundredCharactersIsNotTruncated() throws {
        let context = String(repeating: "a", count: AsrContext.maximumCharacterCount)
        try writeContext(context)

        XCTAssertEqual(AsrContext.current(), context)
    }

    private func writeContext(
        _ contents: String,
        modificationDate: Date? = nil
    ) throws {
        try contents.write(to: contextURL, atomically: true, encoding: .utf8)
        if let modificationDate {
            try FileManager.default.setAttributes(
                [.modificationDate: modificationDate],
                ofItemAtPath: contextURL.path
            )
        }
    }
}
