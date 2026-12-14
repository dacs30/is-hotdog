import CoreVideo
import XCTest
@testable import SeeFood

final class DetectorTests: XCTestCase {
    func testEmptyOrImpossibleBoxCountsAreRejected() {
        for shape in [[1, 84, 0], [1, Int.max, 84]] {
            XCTAssertThrowsError(try Detection(scores: Data(), shape: shape))
        }
    }

    func testOnlyHotdogChannelCountsInEitherLayout() throws {
        for channelsFirst in [true, false] {
            var scores = [Float](repeating: 0, count: 84 * 3)
            let shape = channelsFirst ? [1, 84, 3] : [1, 3, 84]
            scores[channelsFirst ? 55 * 3 : 55] = 0.99
            let lastBox = channelsFirst ? 56 * 3 + 2 : 2 * 84 + 56
            scores[lastBox] = 0.5
            func result() throws -> Detection {
                try Detection(scores: scores.withUnsafeBytes { Data($0) }, shape: shape)
            }
            XCTAssertFalse(try result().isHotdog)
            scores[lastBox] = 0.75
            XCTAssertEqual(try result().confidence, 0.75)
            XCTAssertTrue(try result().isHotdog)
        }
    }

    func testUprightPaddedBGRAFrameBecomesNormalizedRGB() throws {
        let frame = try Self.makeBlankFrame()
        CVPixelBufferLockBaseAddress(frame, [])
        let bytes = CVPixelBufferGetBaseAddress(frame)!.assumingMemoryBound(to: UInt8.self)
        for x in 0..<4 {
            bytes[x * 4 + 2] = 255
            bytes[CVPixelBufferGetBytesPerRow(frame) + x * 4] = 128
        }
        CVPixelBufferUnlockBaseAddress(frame, [])
        var input = FrameInput(size: 2)
        try input.update(frame)
        let values = input.data.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
        XCTAssertEqual(Array(values.prefix(6)), [1, 0, 0, 1, 0, 0])
        XCTAssertEqual(values[6], 0)
        XCTAssertEqual(values[7], 0)
        XCTAssertEqual(values[8], 128 / 255, accuracy: 0.00001)
    }

    static func makeBlankFrame() throws -> CVPixelBuffer {
        var buffer: CVPixelBuffer?
        XCTAssertEqual(CVPixelBufferCreate(nil, 4, 2, kCVPixelFormatType_32BGRA, nil, &buffer), kCVReturnSuccess)
        let frame = try XCTUnwrap(buffer)
        CVPixelBufferLockBaseAddress(frame, [])
        memset(CVPixelBufferGetBaseAddress(frame)!, 0, CVPixelBufferGetBytesPerRow(frame) * 2)
        CVPixelBufferUnlockBaseAddress(frame, [])
        return frame
    }
}
