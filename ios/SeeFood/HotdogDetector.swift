import CoreVideo
import Foundation
import TensorFlowLite

final class HotdogDetector {
    private let interpreter: Interpreter
    private var input: FrameInput

    init() throws {
        guard let path = Bundle.main.path(forResource: "yolov8n", ofType: "tflite") else {
            throw DetectorError.missingModel
        }
        var options = Interpreter.Options()
        options.threadCount = min(4, ProcessInfo.processInfo.activeProcessorCount)
        interpreter = try Interpreter(modelPath: path, options: options)
        try interpreter.allocateTensors()
        let tensor = try interpreter.input(at: 0)
        let dims = tensor.shape.dimensions
        guard tensor.dataType == .float32, dims.count == 4, dims[0] == 1,
              dims[1] > 0, dims[1] == dims[2], dims[3] == 3 else { throw DetectorError.invalidTensor }
        input = FrameInput(size: dims[1])
    }

    func detect(_ frame: CVPixelBuffer) throws -> Detection {
        try input.update(frame)
        try interpreter.copy(input.data, toInputAt: 0)
        try interpreter.invoke()
        let output = try interpreter.output(at: 0)
        guard output.dataType == .float32 else { throw DetectorError.invalidTensor }
        return try Detection(scores: output.data, shape: output.shape.dimensions)
    }
}
