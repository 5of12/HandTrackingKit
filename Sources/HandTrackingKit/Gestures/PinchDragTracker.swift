import CoreGraphics

/// One hand dragging while pinched.
public struct PinchDrag: Sendable, Equatable {
    public enum Phase: Sendable, Equatable {
        case began
        case changed
        /// The pinch was released or the hand was lost. `location` is the last known position.
        case ended
    }

    public let side: HandSide
    public let phase: Phase
    /// Pinch point when the drag began (Vision-normalized).
    public let startLocation: CGPoint
    /// Current pinch point (Vision-normalized).
    public let location: CGPoint
    /// Movement since the previous update, in Vision-normalized units.
    public let delta: CGVector

    /// Total movement since the drag began, in Vision-normalized units.
    public var translation: CGVector {
        CGVector(dx: location.x - startLocation.x, dy: location.y - startLocation.y)
    }
}

/// Tracks one-handed pinch-drags, using the pinch point midway between thumb and index tips.
///
/// Feed it the same hands you give `HandGestureDetector`, plus the detector's
/// `pinchingSides`, so drags follow the detector's pinch hysteresis.
public struct PinchDragTracker: Sendable {
    private struct Active: Sendable {
        var start: CGPoint
        var last: CGPoint
    }

    private var active: [HandSide: Active] = [:]

    public init() {}

    /// Returns a `.began`, `.changed` or `.ended` drag for each side that is or was pinching.
    public mutating func update(hands: [HandPose], pinchingSides: Set<HandSide>) -> [PinchDrag] {
        var current: [HandSide: CGPoint] = [:]
        for hand in hands where pinchingSides.contains(hand.side) && current[hand.side] == nil {
            if let point = hand.pinchPoint {
                current[hand.side] = point
            }
        }

        var drags: [PinchDrag] = []
        for side in HandSide.allCases {
            switch (active[side], current[side]) {
            case (nil, let point?):
                active[side] = Active(start: point, last: point)
                drags.append(PinchDrag(side: side, phase: .began, startLocation: point,
                                       location: point, delta: .zero))
            case (let state?, let point?):
                active[side]?.last = point
                drags.append(PinchDrag(side: side, phase: .changed, startLocation: state.start, location: point,
                                       delta: CGVector(dx: point.x - state.last.x, dy: point.y - state.last.y)))
            case (let state?, nil):
                active[side] = nil
                drags.append(PinchDrag(side: side, phase: .ended, startLocation: state.start,
                                       location: state.last, delta: .zero))
            case (nil, nil):
                break
            }
        }
        return drags
    }

    /// Forget any drags in progress without reporting `.ended`.
    public mutating func reset() {
        active = [:]
    }
}
