import CoreGraphics
import CoreVideo
import Vision

/// Synchronous Vision hand tracker.
///
/// Call it from your capture queue (for example inside
/// `captureOutput(_:didOutput:from:)`) and set
/// `AVCaptureVideoDataOutput.alwaysDiscardsLateVideoFrames` so slow frames are dropped.
public struct HandTracker: Sendable {
    /// Joints below this Vision confidence are discarded.
    public var confidenceThreshold: Float
    /// Maximum number of hands Vision should return.
    public var maximumHandCount: Int

    public init(confidenceThreshold: Float = 0.3, maximumHandCount: Int = 2) {
        self.confidenceThreshold = confidenceThreshold
        self.maximumHandCount = maximumHandCount
    }

    /// Detects raw hand skeletons, sorted left to right by wrist position.
    ///
    /// - Parameters:
    ///   - pixelBuffer: The camera or video frame.
    ///   - orientation: Orientation of the buffer relative to upright.
    ///   - mirrorX: Pass `true` when the frame is shown mirrored (front camera),
    ///     so left-to-right ordering matches what the user sees. Joint
    ///     positions themselves are never mirrored.
    public func detectSkeletons(in pixelBuffer: CVPixelBuffer,
                                orientation: CGImagePropertyOrientation = .up,
                                mirrorX: Bool = false) throws -> [HandSkeleton] {
        let request = VNDetectHumanHandPoseRequest()
        request.maximumHandCount = maximumHandCount

        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer,
                                            orientation: orientation,
                                            options: [:])
        try handler.perform([request])

        guard let observations = request.results, observations.isEmpty == false else {
            return []
        }

        var hands: [HandSkeleton] = []
        for observation in observations.prefix(maximumHandCount) {
            guard let allPoints = try? observation.recognizedPoints(.all) else { continue }

            var joints: HandJoints = [:]
            for (joint, point) in allPoints where point.confidence >= confidenceThreshold {
                joints[joint] = CGPoint(x: point.location.x, y: point.location.y)
            }
            guard let wrist = joints[.wrist] else { continue }

            hands.append(
                HandSkeleton(
                    sideHint: Self.side(from: observation.chirality),
                    wristX: mirrorX ? (1.0 - wrist.x) : wrist.x,
                    joints: joints
                )
            )
        }

        return hands.sorted { $0.wristX < $1.wristX }
    }

    /// Detects hands and derives side, pinch and grab strength for each.
    public func detectHands(in pixelBuffer: CVPixelBuffer,
                            orientation: CGImagePropertyOrientation = .up,
                            mirrorX: Bool = false) throws -> [HandPose] {
        let skeletons = try detectSkeletons(in: pixelBuffer, orientation: orientation, mirrorX: mirrorX)
        return Self.poses(from: skeletons)
    }

    /// Converts skeletons into poses. When Vision gives no chirality, the
    /// leftmost hand is treated as left and the next as right.
    public static func poses(from skeletons: [HandSkeleton]) -> [HandPose] {
        skeletons.enumerated().map { index, skeleton in
            let fallback: HandSide = index == 0 ? .left : .right
            return HandPose(
                side: skeleton.sideHint ?? fallback,
                points: skeleton.joints,
                pinchStrength: HandStrengthEstimator.pinchStrength(for: skeleton.joints),
                grabStrength: HandStrengthEstimator.grabStrength(for: skeleton.joints)
            )
        }
    }

    static func side(from chirality: VNChirality) -> HandSide? {
        switch chirality {
        case .left: return .left
        case .right: return .right
        default: return nil
        }
    }
}
