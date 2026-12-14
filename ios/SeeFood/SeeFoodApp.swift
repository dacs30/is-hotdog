import AVFoundation
import SwiftUI

@main
struct SeeFoodApp: App {
    var body: some Scene { WindowGroup { CameraScreen() } }
}

private struct CameraScreen: View {
    @Environment(\.scenePhase) private var phase
    @Environment(\.openURL) private var openURL
    @StateObject private var camera = Camera()

    var body: some View {
        ZStack(alignment: .bottom) {
            Preview(session: camera.session).ignoresSafeArea()
            VStack(spacing: 8) {
                switch camera.state {
                case .waiting: Text("Starting camera...")
                case .permissionDenied:
                    Text("Camera access is needed for detection.")
                    Button("Open Settings") { openURL(URL(string: UIApplication.openSettingsURLString)!) }
                case .error(let message): Text(message)
                case .result(let result):
                    Text(result.isHotdog ? "HOTDOG" : "NOT HOTDOG")
                        .font(.largeTitle.bold()).padding()
                        .background(result.isHotdog ? Color.green : Color.red)
                    Text(String(format: "Confidence: %.1f%%", result.confidence * 100))
                        .monospacedDigit()
                }
            }
            .padding().foregroundColor(.white).background(.black.opacity(0.7)).padding()
        }
        .background(Color.black)
        .onAppear { camera.setActive(phase == .active) }
        .onChange(of: phase) { camera.setActive($0 == .active) }
        .onDisappear { camera.setActive(false) }
    }
}

private final class PreviewView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var preview: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
}

private struct Preview: UIViewRepresentable {
    let session: AVCaptureSession
    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.preview.session = session
        view.preview.videoGravity = .resizeAspectFill
        view.preview.connection?.videoOrientation = .portrait
        return view
    }
    func updateUIView(_ view: PreviewView, context: Context) {}
}
