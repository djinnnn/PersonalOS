import XCTest
@testable import PersonalCore
final class LogicTests: XCTestCase {
    func testHex() { XCTAssertEqual(CoreLogic.normalizedHex(" #aabbcc "), "#AABBCC"); XCTAssertNil(CoreLogic.normalizedHex("#xyz123")); XCTAssertNil(CoreLogic.normalizedHex("##112233")); XCTAssertNil(CoreLogic.normalizedHex("11#2233")) }
    func testClippingAndUnion() {
        let t = Date(timeIntervalSince1970: 0)
        let span = { (a: Double,b: Double) in TimeSpan(start:t.addingTimeInterval(a*60),end:t.addingTimeInterval(b*60)) }
        XCTAssertEqual(CoreLogic.minutes([span(-10,30),span(20,45),span(50,70)],in: DateInterval(start:t,end:t.addingTimeInterval(60*60))),55)
        XCTAssertNil(span(70,80).clipped(to:DateInterval(start:t,end:t.addingTimeInterval(60*60))))
    }
    func testClassification() { XCTAssertEqual(CoreLogic.candidateCategory(text:"科研论文", names:["科研","生活"]),"科研"); XCTAssertNil(CoreLogic.candidateCategory(text:"科研与生活",names:["科研","生活"])); XCTAssertNil(CoreLogic.candidateCategory(text:"想睡觉",names:["科研"])) }
    func testMarker() { let id=UUID(uuidString:"AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE")!; XCTAssertEqual(CoreLogic.marker(id),"[PersonalOS:aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee]") }
}
