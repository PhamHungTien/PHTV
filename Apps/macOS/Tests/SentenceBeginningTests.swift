import XCTest
@testable import PHTV

/// Where the first letter becomes a capital after the cursor was put somewhere:
/// what PHTV reads there decides, as the keys typed there are not known.
final class SentenceBeginningTests: XCTestCase {
    func testASentenceBeginsAfterAnother() {
        for text in ["", "  \n", "Xin chào. ", "Dạ vâng ạ. ", "Thật ư? ", "Hay quá!", "Xong rồi.\n\n", "(Xem lại.) ", "“Chào.” ", "I like it. "] {
            XCTAssertTrue(PHTVFocusedText.beginsSentence(after: text), text)
        }
    }

    func testAFullStopDoesNotAlwaysEndASentence() {
        for text in ["Xin chào", "Xin chào, ", "TP. ", "Q. ", "A. ", "3. ", "Hẹn 12.", "Dr. ", "ThS. ", "Chờ đã... ", "Chờ đã… ", "a/b: "] {
            XCTAssertFalse(PHTVFocusedText.beginsSentence(after: text), text)
        }
    }

    /// One Backspace takes away a letter with its accents, and a whole emoji.
    func testWhereTheDeletedLettersBegin() {
        for (text, count, left) in [
            ("tiếng", 3, "ti"), ("tie\u{302}\u{301}ng", 3, "ti"), ("ok 👨‍👩‍👧", 1, "ok "), ("a", 5, ""), ("", 1, ""), ("abc", 0, "abc"),
        ] {
            let length = (text as NSString).length
            let start = PHTVFocusedText.deletionStart(in: text, caret: length, count: count)
            XCTAssertEqual((text as NSString).substring(to: start), left, text)
        }
        XCTAssertEqual(PHTVFocusedText.deletionStart(in: "abc", caret: 99, count: .max), 0)
        XCTAssertEqual(PHTVFocusedText.deletionStart(in: "abc def", caret: 3, count: 1), 2)
    }
}
