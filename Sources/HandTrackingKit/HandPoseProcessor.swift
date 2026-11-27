import CoreGraphics
import CoreVideo
import ImageIO

/// Async wrapper around `HandTracker` for callers that prefer `await`.
///
/// Calls run one at a time in the order they arrive; frames are not dropped.
/// To avoid a backlog, skip new frames while a call is in flight.
public actor HandPoseProcessor {
    private let tracker: HandTracker
    private var isProcessing = false

    public init(tracker: HandTracker = HandTracker()) {
        self.tracker = tracker
    }

    /// Returns the detected hands (empty if none were found or Vision failed).
    /// The result is optional for source compatibility with MIDIVision; it is
    /// non-`nil` in practice, because the actor never runs two calls at once.
    public func process(pixelBuffer: CVPixelBuffer,
                        orientation: CGImagePropertyOrientation,
                        mirrorX: Bool) async -> [HandPose]? {
        guard isProcessing == false else { return nil }
        isProcessing = true
        defer { isProcessing = false }

        return (try? tracker.detectHands(in: pixelBuffer, orientation: orientation, mirrorX: mirrorX)) ?? []
    }
}
