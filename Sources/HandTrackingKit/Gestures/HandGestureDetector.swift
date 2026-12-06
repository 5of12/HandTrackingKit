import CoreGraphics
import Foundation

/// A discrete gesture event for one hand.
public struct HandGestureEvent: Identifiable, Sendable {
    public enum Kind: String, Sendable {
        case pinchStarted
        case pinchEnded
        case grabStarted
        case grabEnded
        /// A quick pinch and release. `tapCount` says whether it was a single, double or triple tap.
        case tap
    }

    public let id: UUID
    public let kind: Kind
    public let side: HandSide
    public let timestamp: TimeInterval
    /// Set for `.tap` events: 1 for a single tap, 2 for a double tap, and so on.
    public let tapCount: Int?

    public init(id: UUID = UUID(),
                kind: Kind,
                side: HandSide,
                timestamp: TimeInterval,
                tapCount: Int?) {
        self.id = id
        self.kind = kind
        self.side = side
        self.timestamp = timestamp
        self.tapCount = tapCount
    }
}

/// Turns per-frame pinch and grab strengths into pinch, grab and tap events.
///
/// Uses separate start and end thresholds (hysteresis) so gestures don't
/// flicker. A tap is a pinch that is released within `tapMaxDuration`; taps
/// within `tapMaxGap` of each other count up as double and triple taps.
/// When a hand disappears, its active pinch and grab are ended.
public struct HandGestureDetector: Sendable {
    public struct Configuration: Sendable {
        public var pinchStartThreshold: CGFloat
        public var pinchEndThreshold: CGFloat
        public var grabStartThreshold: CGFloat
        public var grabEndThreshold: CGFloat
        /// Longest pinch, in seconds, that still counts as a tap.
        public var tapMaxDuration: TimeInterval
        /// Longest gap, in seconds, between taps that are counted together.
        public var tapMaxGap: TimeInterval
        /// Highest tap count reported (3 means taps stop counting at triple tap).
        public var maxTapCount: Int

        public init(pinchStartThreshold: CGFloat,
                    pinchEndThreshold: CGFloat,
                    grabStartThreshold: CGFloat,
                    grabEndThreshold: CGFloat,
                    tapMaxDuration: TimeInterval,
                    tapMaxGap: TimeInterval,
                    maxTapCount: Int) {
            self.pinchStartThreshold = pinchStartThreshold
            self.pinchEndThreshold = pinchEndThreshold
            self.grabStartThreshold = grabStartThreshold
            self.grabEndThreshold = grabEndThreshold
            self.tapMaxDuration = tapMaxDuration
            self.tapMaxGap = tapMaxGap
            self.maxTapCount = maxTapCount
        }

        public static let `default` = Configuration(
            pinchStartThreshold: 0.72,
            pinchEndThreshold: 0.48,
            grabStartThreshold: 0.68,
            grabEndThreshold: 0.4,
            tapMaxDuration: 0.22,
            tapMaxGap: 0.33,
            maxTapCount: 3
        )
    }

    struct HandState: Sendable {
        var isPinching = false
        var isGrabbing = false
        var pinchStartTime: TimeInterval? = nil
        var lastTapTime: TimeInterval? = nil
        var tapCount: Int = 0
    }

    public private(set) var configuration: Configuration
    private var states: [HandSide: HandState] = [:]

    public init(configuration: Configuration = .default) {
        self.configuration = configuration
    }

    /// Sides that are currently pinching.
    public var pinchingSides: Set<HandSide> {
        Set(states.filter { $0.value.isPinching }.keys)
    }

    /// Sides that are currently grabbing.
    public var grabbingSides: Set<HandSide> {
        Set(states.filter { $0.value.isGrabbing }.keys)
    }

    /// Feed one frame of hands. `timestamp` is in seconds and must increase
    /// (for example the frame's presentation time). Returns the events this frame produced.
    public mutating func process(hands: [HandPose], timestamp: TimeInterval) -> [HandGestureEvent] {
        var events: [HandGestureEvent] = []
        var seenSides = Set<HandSide>()

        for hand in hands {
            seenSides.insert(hand.side)
            var state = states[hand.side] ?? HandState()

            if state.isPinching == false && hand.pinchStrength >= configuration.pinchStartThreshold {
                state.isPinching = true
                state.pinchStartTime = timestamp
                events.append(HandGestureEvent(kind: .pinchStarted, side: hand.side, timestamp: timestamp, tapCount: nil))
            } else if state.isPinching && hand.pinchStrength <= configuration.pinchEndThreshold {
                state.isPinching = false
                events.append(HandGestureEvent(kind: .pinchEnded, side: hand.side, timestamp: timestamp, tapCount: nil))

                if let start = state.pinchStartTime, (timestamp - start) <= configuration.tapMaxDuration {
                    let gap = timestamp - (state.lastTapTime ?? 0)
                    if gap <= configuration.tapMaxGap {
                        state.tapCount = min(state.tapCount + 1, configuration.maxTapCount)
                    } else {
                        state.tapCount = 1
                    }
                    state.lastTapTime = timestamp
                    events.append(HandGestureEvent(kind: .tap, side: hand.side, timestamp: timestamp, tapCount: state.tapCount))
                }

                state.pinchStartTime = nil
            }

            if state.isGrabbing == false && hand.grabStrength >= configuration.grabStartThreshold {
                state.isGrabbing = true
                events.append(HandGestureEvent(kind: .grabStarted, side: hand.side, timestamp: timestamp, tapCount: nil))
            } else if state.isGrabbing && hand.grabStrength <= configuration.grabEndThreshold {
                state.isGrabbing = false
                events.append(HandGestureEvent(kind: .grabEnded, side: hand.side, timestamp: timestamp, tapCount: nil))
            }

            states[hand.side] = state
        }

        for (side, state) in states where seenSides.contains(side) == false {
            var updatedState = state
            if updatedState.isPinching {
                events.append(HandGestureEvent(kind: .pinchEnded, side: side, timestamp: timestamp, tapCount: nil))
                updatedState.isPinching = false
                updatedState.pinchStartTime = nil
            }
            if updatedState.isGrabbing {
                events.append(HandGestureEvent(kind: .grabEnded, side: side, timestamp: timestamp, tapCount: nil))
                updatedState.isGrabbing = false
            }
            states[side] = updatedState
        }

        return events
    }
}
