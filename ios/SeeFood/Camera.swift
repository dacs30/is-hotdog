import AVFoundation
import Combine

final class Camera: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    enum State {
        case waiting, permissionDenied, error(String), result(Detection)
    }

    @Published private(set) var state: State = .waiting
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "SeeFood.capture", qos: .userInitiated)
    private var detector: HotdogDetector?
    private var active = false
    private var requestingPermission = false

    func setActive(_ value: Bool) {
        queue.async {
            self.active = value
            if value {
                self.start()
            } else {
                self.session.stopRunning()
                self.publish(.waiting)
            }
        }
    }

    private func start() {
        guard active else { return }
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else {
            publish(.error("No rear camera available."))
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: break
        case .notDetermined:
            guard !requestingPermission else { return }
            requestingPermission = true
            AVCaptureDevice.requestAccess(for: .video) { _ in
                self.queue.async {
                    self.requestingPermission = false
                    self.start()
                }
            }
            return
        default:
            publish(.permissionDenied)
            return
        }

        do {
            if detector == nil { detector = try HotdogDetector() }
            if session.inputs.isEmpty { try configure(device) }
            if !session.isRunning { session.startRunning() }
            if !session.isRunning { publish(.error("Camera could not start.")) }
        } catch {
            publish(.error("Could not start detection: \(error.localizedDescription)"))
        }
    }

    private func configure(_ device: AVCaptureDevice) throws {
        let input = try AVCaptureDeviceInput(device: device)
        let output = AVCaptureVideoDataOutput()
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        output.alwaysDiscardsLateVideoFrames = true
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        if session.canSetSessionPreset(.vga640x480) { session.sessionPreset = .vga640x480 }
        guard session.canAddInput(input) else { throw CameraError.unsupported }
        session.addInput(input)
        guard session.canAddOutput(output) else {
            session.removeInput(input)
            throw CameraError.unsupported
        }
        session.addOutput(output)
        output.connection(with: .video)?.videoOrientation = .portrait
        output.setSampleBufferDelegate(self, queue: queue)
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sample: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard active, let detector, let frame = CMSampleBufferGetImageBuffer(sample) else { return }
        do { publish(.result(try detector.detect(frame))) }
        catch {
            session.stopRunning()
            publish(.error("Could not analyze the camera frame."))
        }
    }

    private func publish(_ value: State) {
        DispatchQueue.main.async { self.state = value }
    }
}

private enum CameraError: LocalizedError {
    case unsupported
    var errorDescription: String? { "Unsupported camera configuration." }
}
