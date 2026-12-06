import CoreGraphics
import Foundation
import HandTrackingKit
import Observation

/// Runs the package's gesture recognizers on each frame and drives a card you
/// can move with one-hand pinch-drag and zoom/rotate with a two-hand pinch.
@MainActor
@Observable
final class GestureModel {
    struct TapBurst: Identifiable {
        let id = UUID()
        let location: CGPoint      // Vision-normalized
        let count: Int
        let side: HandSide
        let time: TimeInterval     // system uptime, for the fade-out
    }

    /// Card centre in Vision-normalized coordinates, so it maps onto the preview like the joints.
    private(set) var cardCenter = CGPoint(x: 0.5, y: 0.5)
    private(set) var cardScale: CGFloat = 1
    /// Rotation for SwiftUI's `rotationEffect`, in radians (clockwise on screen).
    private(set) var cardRotation: CGFloat = 0
    private(set) var isDragging = false
    private(set) var isTwoHandActive = false
    private(set) var grabbingSides: Set<HandSide> = []
    private(set) var tapBursts: [TapBurst] = []
    private(set) var lastEvent = "Pinch with one hand to drag, two hands to zoom and rotate, quick pinch to tap"

    @ObservationIgnored private var detector = HandGestureDetector()
    @ObservationIgnored private var dragTracker = PinchDragTracker()
    @ObservationIgnored private var twoHandTracker = TwoHandPinchTracker()
    @ObservationIgnored private var scaleAtStart: CGFloat = 1

    static let burstLifetime: TimeInterval = 0.6

    /// - Parameters:
    ///   - timestamp: The frame's capture time in seconds.
    ///   - mirrored: Whether the preview is mirrored, so rotation matches what the user sees.
    func update(hands: [HandPose], timestamp: TimeInterval, mirrored: Bool) {
        let events = detector.process(hands: hands, timestamp: timestamp)
        let pinching = detector.pinchingSides
        grabbingSides = detector.grabbingSides

        // Taps
        let now = ProcessInfo.processInfo.systemUptime
        tapBursts.removeAll { now - $0.time > Self.burstLifetime }
        for event in events {
            if event.kind == .tap,
               let hand = hands.first(where: { $0.side == event.side }),
               let location = hand.pinchPoint {
                let count = event.tapCount ?? 1
                tapBursts.append(TapBurst(location: location, count: count, side: event.side, time: now))
            }
            if let text = Self.describe(event) { lastEvent = text }
        }

        // Two-hand zoom and rotate take priority over dragging.
        if let pinch = twoHandTracker.update(hands: hands, pinchingSides: pinching) {
            if pinch.didBegin {
                scaleAtStart = cardScale
                lastEvent = "Two-hand pinch: zoom and rotate"
            }
            cardScale = min(max(scaleAtStart * pinch.scale, 0.4), 3)
            // Vision angles are counter-clockwise with y up. SwiftUI rotates clockwise
            // with y down, and a mirrored preview flips direction again.
            cardRotation += mirrored ? pinch.rotationDelta : -pinch.rotationDelta
            isTwoHandActive = true
            isDragging = false
            dragTracker.reset()
            return
        }
        isTwoHandActive = false

        // One-hand drag: follow the first hand that is dragging.
        let drags = dragTracker.update(hands: hands, pinchingSides: pinching)
        let moving = drags.first { $0.phase != .ended }
        if let moving {
            cardCenter.x = min(max(cardCenter.x + moving.delta.dx, 0.05), 0.95)
            cardCenter.y = min(max(cardCenter.y + moving.delta.dy, 0.05), 0.95)
        }
        isDragging = moving != nil
    }

    func reset() {
        cardCenter = CGPoint(x: 0.5, y: 0.5)
        cardScale = 1
        cardRotation = 0
    }

    private static func describe(_ event: HandGestureEvent) -> String? {
        let hand = event.side == .left ? "Left" : "Right"
        switch event.kind {
        case .tap:
            switch event.tapCount ?? 1 {
            case 1: return "\(hand) tap"
            case 2: return "\(hand) double tap"
            default: return "\(hand) triple tap"
            }
        case .grabStarted: return "\(hand) grab"
        case .pinchStarted: return "\(hand) pinch"
        case .pinchEnded, .grabEnded: return nil
        }
    }
}
