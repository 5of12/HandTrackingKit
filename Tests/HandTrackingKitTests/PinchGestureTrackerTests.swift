import CoreGraphics
import Testing
@testable import HandTrackingKit

/// A hand whose pinch point is exactly `pinch`.
private func hand(_ side: HandSide, pinch: CGPoint) -> HandPose {
    HandPose(side: side,
             points: [.thumbTip: CGPoint(x: pinch.x - 0.01, y: pinch.y),
                      .indexTip: CGPoint(x: pinch.x + 0.01, y: pinch.y)],
             pinchStrength: 1, grabStrength: 0)
}

private func close(_ a: CGFloat, _ b: CGFloat) -> Bool { abs(a - b) < 0.0001 }

@Suite("Pinch-drag tracking")
struct PinchDragTrackerTests {
    @Test("Drag begins, changes and ends with translation and per-frame delta")
    func lifecycle() throws {
        var tracker = PinchDragTracker()

        let began = tracker.update(hands: [hand(.left, pinch: CGPoint(x: 0.2, y: 0.2))], pinchingSides: [.left])
        #expect(began.count == 1)
        #expect(began.first?.phase == .began)

        _ = tracker.update(hands: [hand(.left, pinch: CGPoint(x: 0.3, y: 0.25))], pinchingSides: [.left])
        let changedResult = tracker.update(hands: [hand(.left, pinch: CGPoint(x: 0.4, y: 0.3))],
                                                  pinchingSides: [.left]).first
        let changed = try #require(changedResult)
        #expect(changed.phase == .changed)
        #expect(close(changed.delta.dx, 0.1) && close(changed.delta.dy, 0.05))
        #expect(close(changed.translation.dx, 0.2) && close(changed.translation.dy, 0.1))

        let endedResult = tracker.update(hands: [hand(.left, pinch: CGPoint(x: 0.9, y: 0.9))],
                                                pinchingSides: []).first
        let ended = try #require(endedResult)
        #expect(ended.phase == .ended)
        #expect(close(ended.location.x, 0.4), "ended reports the last pinched location")

        #expect(tracker.update(hands: [], pinchingSides: []).isEmpty)
    }

    @Test("Losing the hand ends its drag; other hand is unaffected")
    func handLost() {
        var tracker = PinchDragTracker()
        _ = tracker.update(hands: [hand(.left, pinch: .zero), hand(.right, pinch: CGPoint(x: 1, y: 1))],
                           pinchingSides: [.left, .right])
        let drags = tracker.update(hands: [hand(.right, pinch: CGPoint(x: 1, y: 1))], pinchingSides: [.left, .right])
        #expect(drags.first { $0.side == .left }?.phase == .ended)
        #expect(drags.first { $0.side == .right }?.phase == .changed)
    }

    @Test("Hands that are not pinching are ignored")
    func notPinching() {
        var tracker = PinchDragTracker()
        #expect(tracker.update(hands: [hand(.left, pinch: .zero)], pinchingSides: []).isEmpty)
    }
}

@Suite("Two-hand pinch zoom and rotate")
struct TwoHandPinchTrackerTests {
    @Test("Needs both hands pinching")
    func needsBoth() {
        var tracker = TwoHandPinchTracker()
        let hands = [hand(.left, pinch: CGPoint(x: 0.4, y: 0.5)), hand(.right, pinch: CGPoint(x: 0.6, y: 0.5))]
        #expect(tracker.update(hands: hands, pinchingSides: [.left]) == nil)
        #expect(tracker.update(hands: [hands[0]], pinchingSides: [.left, .right]) == nil)
    }

    @Test("Scale is relative to the starting distance")
    func scale() throws {
        var tracker = TwoHandPinchTracker()
        let startResult = tracker.update(
            hands: [hand(.left, pinch: CGPoint(x: 0.4, y: 0.5)), hand(.right, pinch: CGPoint(x: 0.6, y: 0.5))],
            pinchingSides: [.left, .right])
        let start = try #require(startResult)
        #expect(start.didBegin)
        #expect(close(start.scale, 1))
        #expect(close(start.midpoint.x, 0.5))

        let apartResult = tracker.update(
            hands: [hand(.left, pinch: CGPoint(x: 0.3, y: 0.5)), hand(.right, pinch: CGPoint(x: 0.7, y: 0.5))],
            pinchingSides: [.left, .right])
        let apart = try #require(apartResult)
        #expect(apart.didBegin == false)
        #expect(close(apart.scale, 2))
    }

    @Test("Rotation accumulates counter-clockwise and unwraps across ±π")
    func rotation() throws {
        var tracker = TwoHandPinchTracker()
        let both: Set<HandSide> = [.left, .right]
        func update(angle: CGFloat) -> TwoHandPinch? {
            let c = CGPoint(x: 0.5, y: 0.5), r: CGFloat = 0.1
            return tracker.update(hands: [hand(.left, pinch: CGPoint(x: c.x - r * cos(angle), y: c.y - r * sin(angle))),
                                          hand(.right, pinch: CGPoint(x: c.x + r * cos(angle), y: c.y + r * sin(angle)))],
                                  pinchingSides: both)
        }

        _ = update(angle: 0)
        let quarterResult = update(angle: .pi / 2)
        let quarter = try #require(quarterResult)
        #expect(close(quarter.rotationDelta, .pi / 2))
        // Crossing from just under +π to just over -π is a small positive step, not a jump of -2π.
        _ = update(angle: .pi * 0.95)
        let wrappedResult = update(angle: -.pi * 0.95)
        let wrapped = try #require(wrappedResult)
        #expect(close(wrapped.rotationDelta, .pi * 0.1))
        #expect(close(wrapped.rotation, .pi * 1.05))
    }

    @Test("Releasing a hand ends the gesture; pinching again starts a new one")
    func restart() throws {
        var tracker = TwoHandPinchTracker()
        let hands = [hand(.left, pinch: CGPoint(x: 0.4, y: 0.5)), hand(.right, pinch: CGPoint(x: 0.6, y: 0.5))]
        _ = tracker.update(hands: hands, pinchingSides: [.left, .right])
        #expect(tracker.update(hands: hands, pinchingSides: [.right]) == nil)
        let againResult = tracker.update(hands: hands, pinchingSides: [.left, .right])
        let again = try #require(againResult)
        #expect(again.didBegin)
        #expect(close(again.rotation, 0))
    }
}

@Suite("Detector pinching sides")
struct DetectorPinchingSidesTests {
    @Test("pinchingSides and grabbingSides follow events")
    func sides() {
        var detector = HandGestureDetector()
        let pinching = HandPose(side: .left, points: [:], pinchStrength: 0.9, grabStrength: 0.9)
        _ = detector.process(hands: [pinching], timestamp: 0)
        #expect(detector.pinchingSides == [.left])
        #expect(detector.grabbingSides == [.left])
        _ = detector.process(hands: [], timestamp: 0.1)
        #expect(detector.pinchingSides.isEmpty)
        #expect(detector.grabbingSides.isEmpty)
    }
}
