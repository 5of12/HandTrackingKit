@preconcurrency import AVFoundation
import HandTrackingKit
import Observation

/// Owns the capture session and publishes tracked hands to the UI.
@MainActor
@Observable
final class CameraModel {
    enum Status: Equatable {
        case idle
        case running
        case denied
        case unavailable
    }

    private(set) var status: Status = .idle
    private(set) var hands: [HandPose] = []
    /// Size of the oriented frame given to Vision, used to map points onto the preview.
    private(set) var frameSize: CGSize = .zero
    /// The preview is mirrored (front camera), so overlay points are mirrored too.
    let isMirrored = true

    let session = AVCaptureSession()
    let gestures = GestureModel()
    @ObservationIgnored private var frameProcessor: FrameProcessor?

    func start() async {
        guard status == .idle else { return }

        guard await AVCaptureDevice.requestAccess(for: .video) else {
            status = .denied
            return
        }
        guard let device = Self.frontCamera(),
              let input = try? AVCaptureDeviceInput(device: device) else {
            status = .unavailable
            return
        }

        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]

        session.beginConfiguration()
        session.sessionPreset = .high
        guard session.canAddInput(input), session.canAddOutput(output) else {
            session.commitConfiguration()
            status = .unavailable
            return
        }
        session.addInput(input)
        session.addOutput(output)

        if let connection = output.connection(with: .video) {
            // Vision gets unmirrored frames; the overlay mirrors points to match the preview.
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = false
            }
            #if os(iOS)
            // The example is portrait-only, so rotate buffers upright once here.
            if connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
            #endif
        }
        session.commitConfiguration()

        let processor = FrameProcessor(mirrorX: isMirrored) { [weak self] hands, size, timestamp in
            Task { @MainActor in
                guard let self else { return }
                self.hands = hands
                self.frameSize = size
                self.gestures.update(hands: hands, timestamp: timestamp, mirrored: self.isMirrored)
            }
        }
        output.setSampleBufferDelegate(processor, queue: processor.queue)
        frameProcessor = processor

        let session = session
        await Task.detached { session.startRunning() }.value
        status = .running
    }

    func stop() {
        let session = session
        Task.detached { session.stopRunning() }
        status = .idle
        hands = []
    }

    private static func frontCamera() -> AVCaptureDevice? {
        #if os(iOS)
        AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)
            ?? AVCaptureDevice.default(for: .video)
        #else
        AVCaptureDevice.default(for: .video)
        #endif
    }
}

/// Runs hand tracking on the capture queue. Late frames are dropped by the output.
private final class FrameProcessor: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    let queue = DispatchQueue(label: "HandTrackingExample.frames", qos: .userInitiated)
    private let tracker = HandTracker(confidenceThreshold: 0.3, maximumHandCount: 2)
    private let mirrorX: Bool
    private let onHands: @Sendable ([HandPose], CGSize, TimeInterval) -> Void

    init(mirrorX: Bool, onHands: @escaping @Sendable ([HandPose], CGSize, TimeInterval) -> Void) {
        self.mirrorX = mirrorX
        self.onHands = onHands
    }

    func captureOutput(_ output: AVCaptureOutput,
                       didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let size = CGSize(width: CVPixelBufferGetWidth(pixelBuffer),
                          height: CVPixelBufferGetHeight(pixelBuffer))
        let timestamp = CMSampleBufferGetPresentationTimeStamp(sampleBuffer).seconds
        let hands = (try? tracker.detectHands(in: pixelBuffer, orientation: .up, mirrorX: mirrorX)) ?? []
        onHands(hands, size, timestamp)
    }
}
