import CoreGraphics
import Foundation
import Vision

/// Joint name type used throughout the library. Points are Vision-normalized:
/// `0...1` on both axes, origin at the bottom-left of the (oriented) image.
public typealias HandJoint = VNHumanHandPoseObservation.JointName

/// A dictionary of joints to Vision-normalized points.
public typealias HandJoints = [HandJoint: CGPoint]

public enum HandSide: String, Sendable, CaseIterable {
    case left
    case right
}

/// Raw hand-joint output from Vision, free of any gesture semantics.
public struct HandSkeleton: Sendable {
    /// Chirality reported by Vision, if it could determine one.
    public let sideHint: HandSide?
    /// Wrist x position used for left-to-right ordering (already flipped when `mirrorX` was requested).
    public let wristX: CGFloat
    /// Joints whose confidence met the tracker's threshold.
    public let joints: HandJoints

    public init(sideHint: HandSide?, wristX: CGFloat, joints: HandJoints) {
        self.sideHint = sideHint
        self.wristX = wristX
        self.joints = joints
    }
}

/// A tracked hand with a resolved side and derived pinch/grab strengths.
public struct HandPose: Identifiable, Sendable {
    public let id: UUID
    public let side: HandSide
    /// Vision-normalized joint positions (`0...1`, bottom-left origin).
    public let points: HandJoints
    /// `0` (thumb and index apart) to `1` (touching).
    public let pinchStrength: CGFloat
    /// `0` (open hand) to `1` (fist).
    public let grabStrength: CGFloat

    public init(id: UUID = UUID(),
                side: HandSide,
                points: HandJoints,
                pinchStrength: CGFloat,
                grabStrength: CGFloat) {
        self.id = id
        self.side = side
        self.points = points
        self.pinchStrength = pinchStrength
        self.grabStrength = grabStrength
    }

    /// Human-readable label, e.g. "Left Hand".
    public var label: String {
        side == .left ? "Left Hand" : "Right Hand"
    }

    /// Midpoint between thumb tip and index tip, if both are tracked.
    public var pinchPoint: CGPoint? {
        guard let thumb = points[.thumbTip], let index = points[.indexTip] else { return nil }
        return CGPoint(x: (thumb.x + index.x) * 0.5, y: (thumb.y + index.y) * 0.5)
    }

    /// Average of the palm anchor joints, if at least two are tracked.
    public var palmCenter: CGPoint? {
        HandSkeletonLayout.palmCenter(from: points)
    }
}
