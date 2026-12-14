import Accelerate
import CoreVideo
import Foundation

enum DetectorError: Error {
    case missingModel, invalidTensor, invalidFrame
}

// The capture connection delivers upright BGRA. Stretch to a square (not a
// center crop), then write channels-last RGB floats as on Android.
struct FrameInput {
    let size: Int
    private var scaled: [UInt8]
    private var packedRGB: [UInt8]
    private(set) var data: Data

    init(size: Int) {
        self.size = size
        scaled = Array(repeating: 0, count: size * size * 4)
        packedRGB = Array(repeating: 0, count: size * size * 3)
        data = Data(count: size * size * 3 * MemoryLayout<Float>.size)
    }

    mutating func update(_ frame: CVPixelBuffer) throws {
        guard CVPixelBufferGetPixelFormatType(frame) == kCVPixelFormatType_32BGRA,
              CVPixelBufferLockBaseAddress(frame, .readOnly) == kCVReturnSuccess else {
            throw DetectorError.invalidFrame
        }
        defer { CVPixelBufferUnlockBaseAddress(frame, .readOnly) }
        guard let address = CVPixelBufferGetBaseAddress(frame) else { throw DetectorError.invalidFrame }
        var src = vImage_Buffer(data: address, height: UInt(CVPixelBufferGetHeight(frame)),
                                width: UInt(CVPixelBufferGetWidth(frame)), rowBytes: CVPixelBufferGetBytesPerRow(frame))
        try scaled.withUnsafeMutableBytes { bytes in
            var dst = vImage_Buffer(data: bytes.baseAddress, height: UInt(size), width: UInt(size), rowBytes: size * 4)
            guard vImageScale_ARGB8888(&src, &dst, nil, vImage_Flags(kvImageNoFlags)) == kvImageNoError else {
                throw DetectorError.invalidFrame
            }
            try packedRGB.withUnsafeMutableBufferPointer { rgb in
                var packed = vImage_Buffer(data: rgb.baseAddress, height: UInt(size), width: UInt(size), rowBytes: size * 3)
                guard vImageConvert_BGRA8888toRGB888(&dst, &packed, vImage_Flags(kvImageNoFlags)) == kvImageNoError else {
                    throw DetectorError.invalidFrame
                }
                data.withUnsafeMutableBytes { (raw: UnsafeMutableRawBufferPointer) in
                    let floats = raw.bindMemory(to: Float.self).baseAddress!
                    var scale: Float = 1 / 255
                    vDSP_vfltu8(rgb.baseAddress!, 1, floats, 1, UInt(rgb.count))
                    vDSP_vsmul(floats, 1, &scale, floats, 1, UInt(rgb.count))
                }
            }
        }
    }
}
