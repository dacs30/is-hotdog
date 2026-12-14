import XCTest
@testable import SeeFood

final class ModelTests: XCTestCase {
    func testBundledModelRejectsBlankFrame() throws {
        let frame = try DetectorTests.makeBlankFrame()
        let result = try HotdogDetector().detect(frame)
        XCTAssertFalse(result.isHotdog)
        XCTAssertTrue((0...1).contains(result.confidence))
    }
}
