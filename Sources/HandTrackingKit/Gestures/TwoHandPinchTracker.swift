import CoreGraphics

/// Both hands pinching at once: pinch-zoom and pinch-rotate.
public struct TwoHandPinch: Sendable, Equatable {
    /// True on the first update of a new two-hand pinch.
    public let didBegin: Bool
    /// Left and right pinch points (Vision-normalized).
    public let left: CGPoint
    public let right: CGPoint
    /// Distance between the pinch points divided by the distance when the gesture began.
    /// Above 1 means the hands moved apart (zoom in).
    public let scale: CGFloat
    /// Rotation since the previous update, in radians, wrapped to `-π...π`.
    /// Measured in Vision space: counter-clockwise is positive, y points up, x is not mirrored.
    public let rotationDelta: CGFloat
    /// Total rotation since the gesture began, in radians (sum of `rotationDelta`).
    public let rotation: CGFloat

    public var midpoint: CGPoint {
        CGPoint(x: (left.x + right.x) * 0.5, y: (left.y + right.y) * 0.5)
    }
}

/// Tracks a two-handed pinch for zoom and rotate.
///
/// Feed it the same hands you give `HandGestureDetector`, plus the detector's `pinchingSides`.
public struct TwoHandPinchTracker: Sendable {
    private var isActive = false
    private var startDistance: CGFloat = 0
    private var lastAngle: CGFloat = 0
    private var totalRotation: CGFloat = 0

    public init() {}

    /// Returns the current two-hand pinch, or `nil` when the left and right hands
    /// are not both pinching (which also ends any gesture in progress).
    public mutating func update(hands: [HandPose], pinchingSides: Set<HandSide>) -> TwoHandPinch? {
        var pinchBySide: [HandSide: CGPoint] = [:]
        for hand in hands {
            guard pinchingSides.contains(hand.side) else { continue }
            guard let pinch = hand.pinchPoint else { continue }
            if pinchBySide[hand.side] == nil {
                pinchBySide[hand.side] = pinch
            }
        }

        guard let left = pinchBySide[.left], let right = pinchBySide[.right] else {
            isActive = false
            return nil
        }

        let dx = right.x - left.x
        let dy = right.y - left.y
        let distance = max(0.0001, sqrt(dx * dx + dy * dy))
        let angle = atan2(dy, dx)

        let didBegin = isActive == false
        if didBegin {
            isActive = true
            startDistance = distance
            lastAngle = angle
            totalRotation = 0
        }

        let delta = Self.unwrap(angle - lastAngle)
        lastAngle = angle
        totalRotation += delta

        return TwoHandPinch(
            didBegin: didBegin,
            left: left,
            right: right,
            scale: distance / max(startDistance, 0.0001),
            rotationDelta: delta,
            rotation: totalRotation
        )
    }

    /// End any gesture in progress.
    public mutating func reset() {
        isActive = false
    }

    static func unwrap(_ delta: CGFloat) -> CGFloat {
        let twoPi = CGFloat.pi * 2
        if delta > .pi { return delta - twoPi }
        if delta < -.pi { return delta + twoPi }
        return delta
    }
}
