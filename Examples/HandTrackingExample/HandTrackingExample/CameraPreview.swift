@preconcurrency import AVFoundation
import SwiftUI

/// Aspect-fill camera preview, mirrored to match the overlay.
#if os(iOS)
struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession
    let mirrored: Bool

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        view.mirrored = mirrored
        return view
    }

    func updateUIView(_ view: PreviewView, context: Context) {}

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
        var mirrored = true

        override func layoutSubviews() {
            super.layoutSubviews()
            configureConnection(previewLayer.connection, mirrored: mirrored, rotation: 90)
        }
    }
}
#else
struct CameraPreview: NSViewRepresentable {
    let session: AVCaptureSession
    let mirrored: Bool

    func makeNSView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        view.mirrored = mirrored
        return view
    }

    func updateNSView(_ view: PreviewView, context: Context) {}

    final class PreviewView: NSView {
        let previewLayer = AVCaptureVideoPreviewLayer()
        var mirrored = true

        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
            layer = previewLayer
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

        override func layout() {
            super.layout()
            configureConnection(previewLayer.connection, mirrored: mirrored, rotation: 0)
        }
    }
}
#endif

/// The preview connection only exists once the session has inputs, so this is
/// re-applied on layout.
private func configureConnection(_ connection: AVCaptureConnection?, mirrored: Bool, rotation: CGFloat) {
    guard let connection else { return }
    if connection.isVideoMirroringSupported {
        connection.automaticallyAdjustsVideoMirroring = false
        connection.isVideoMirrored = mirrored
    }
    if connection.isVideoRotationAngleSupported(rotation) {
        connection.videoRotationAngle = rotation
    }
}
