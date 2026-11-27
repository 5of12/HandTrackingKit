import CoreGraphics
import CoreVideo
import ImageIO

/// Async wrapper around `HandTracker` for callers that prefer `await`.
///
/// Frames that arrive while a previous frame is still being processed are
/// dropped (the call returns `nil`), so it never builds a backlog.
public actor HandPoseProcessor {
    private let tracker: HandTracker
    private var isProcessing = false

    public init(tracker: HandTracker = HandTracker()) {
        self.tracker = tracker
    }

    /// Returns `nil` when the frame was dropped, or the detected hands
    /// (empty if none were found or Vision failed).
    public func process(pixelBuffer: CVPixelBuffer,
                        orientation: CGImagePropertyOrientation,
                        mirrorX: Bool) async -> [HandPose]? {
        guard isProcessing == false else { return nil }
        isProcessing = true
        defer { isProcessing = false }

        return (try? tracker.detectHands(in: pixelBuffer, orientation: orientation, mirrorX: mirrorX)) ?? []
    }
}
