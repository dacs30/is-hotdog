import Foundation

struct Detection {
    let confidence: Float
    var isHotdog: Bool { confidence > 0.5 }

    init(scores: Data, shape: [Int]) throws {
        guard shape.count == 3, shape[0] == 1, shape[1] == 84 || shape[2] == 84 else {
            throw DetectorError.invalidTensor
        }
        let channelsFirst = shape[1] == 84
        let boxes = channelsFirst ? shape[2] : shape[1]
        let bytesPerBox = 84 * MemoryLayout<Float>.size
        guard boxes > 0, scores.count.isMultiple(of: bytesPerBox),
              scores.count / bytesPerBox == boxes else { throw DetectorError.invalidTensor }
        // Four box coordinates precede COCO class 52 (hot dog).
        let first = channelsFirst ? 56 * boxes : 56
        confidence = scores.withUnsafeBytes { bytes in
            var best: Float = 0
            for i in 0..<boxes {
                let index = first + i * (channelsFirst ? 1 : 84)
                best = max(best, bytes.loadUnaligned(fromByteOffset: index * 4, as: Float.self))
            }
            return best
        }
    }
}
