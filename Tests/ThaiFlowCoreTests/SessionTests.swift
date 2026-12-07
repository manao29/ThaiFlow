import XCTest
@testable import ThaiFlowCore

final class SessionTests: XCTestCase {
    func testShortPressCannotStartAfterRelease() {
        var s = Session(); let token = s.arm()!; s.cancel()
        XCTAssertFalse(s.begin(token)); XCTAssertEqual(s.phase,.idle)
    }
    func testStaleCallbacksCannotMutateNewSession() {
        var s = Session(); let old = s.arm()!; _ = s.begin(old); s.cancel(); let current = s.arm()!; _ = s.begin(current)
        XCTAssertFalse(s.result("เก่า",final:true,token:old)); XCTAssertEqual(s.text,"")
        XCTAssertTrue(s.result("ใหม่",final:false,token:current)); XCTAssertFalse(s.canDeliver)
    }
    func testPartialThenFinalDeliveredExactlyOnce() {
        var s = Session(); let token = s.arm()!; XCTAssertTrue(s.begin(token))
        XCTAssertTrue(s.result("สวัสดี",final:false,token:token)); XCTAssertFalse(s.canDeliver)
        XCTAssertTrue(s.finish()); XCTAssertFalse(s.finish())
        XCTAssertTrue(s.result("สวัสดีครับ",final:true,token:token)); XCTAssertTrue(s.canDeliver)
        s.review(); XCTAssertFalse(s.canDeliver); XCTAssertFalse(s.result("ซ้ำ",final:true,token:token))
    }
    func testErrorRetainsDraftButCannotDeliver() {
        var s = Session(); let token = s.arm()!; _ = s.begin(token); _ = s.result("ข้อความ",final:false,token:token)
        s.fail(); XCTAssertEqual(s.text,"ข้อความ"); XCTAssertFalse(s.canDeliver)
    }
    func testEmptyFinalNeverDelivered() {
        var s = Session(); let token = s.arm()!; _ = s.begin(token); _ = s.result(" \n ",final:true,token:token)
        XCTAssertFalse(s.canDeliver)
    }
    func testBusySessionCannotRearm() {
        var s = Session(); let token = s.arm()!; XCTAssertNil(s.arm()); _ = s.begin(token); XCTAssertNil(s.arm()); _ = s.finish(); XCTAssertNil(s.arm())
    }
    func testThaiCombiningMarksSurviveAndTermsDeduplicate() {
        let text = "น้ำ ผู้หญิง เก้าอี้"
        XCTAssertEqual(TextPolicy.terms("\(text)\n\(text)\n  กรุงเทพฯ  \n\n"),[text,"กรุงเทพฯ"])
        XCTAssertEqual(TextPolicy.terms((0..<150).map { "term\($0)" }.joined(separator:"\n")).count,100)
    }
    func testChangedSelectionOrValueBlocksInsertion() {
        let r = NSRange(location:3,length:2)
        XCTAssertTrue(TextPolicy.matchesSnapshot(original:"ไทย",current:"ไทย",originalRange:r,currentRange:r))
        XCTAssertFalse(TextPolicy.matchesSnapshot(original:"ไทย",current:"ใหม่",originalRange:r,currentRange:r))
        XCTAssertFalse(TextPolicy.matchesSnapshot(original:"ไทย",current:"ไทย",originalRange:r,currentRange:NSRange(location:0,length:0)))
    }
}
