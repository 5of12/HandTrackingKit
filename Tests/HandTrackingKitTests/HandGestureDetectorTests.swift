import CoreGraphics
import Testing
import Vision
@testable import HandTrackingKit

// Moved from MIDIVision along with HandGestureDetector.

@Suite("Hand tracking: multi-hand stability and gestures")
@MainActor
struct MIDIVisionHandTrackingTests {

    // Helper to build a minimal HandPose for tests
    private func makeHand(side: HandSide, pinch: CGFloat, grab: CGFloat) -> HandPose {
        let points: [VNHumanHandPoseObservation.JointName: CGPoint] = [
            .thumbTip: CGPoint(x: side == .left ? 0.3 : 0.7, y: 0.5),
            .indexTip: CGPoint(x: side == .left ? 0.32 : 0.68, y: 0.5),
            .wrist: CGPoint(x: side == .left ? 0.25 : 0.75, y: 0.2)
        ]
        return HandPose(
            side: side,
            points: points,
            pinchStrength: pinch,
            grabStrength: grab
        )
    }

    @Test("Two hands can pinch simultaneously without crash; both emit start and end events")
    func twoHandsPinchStartEnd() async throws {
        var detector = HandGestureDetector() // default configuration
        let t0: TimeInterval = 1.0
        let t1: TimeInterval = t0 + 0.1 // quick pinch (< tapMaxDuration)

        // Frame 1: both start pinching (above start threshold)
        let handsStart = [
            makeHand(side: .left, pinch: 0.9, grab: 0.1),
            makeHand(side: .right, pinch: 0.85, grab: 0.2)
        ]
        let eventsStart = detector.process(hands: handsStart, timestamp: t0)

        // Expect two pinchStarted events, one per side
        #expect(eventsStart.count == 2)
        let startKindsSet = Set(eventsStart.map { $0.kind })
        #expect(startKindsSet == Set([.pinchStarted]))
        let startSidesSet = Set(eventsStart.map { $0.side })
        #expect(startSidesSet == Set([.left, .right]))

        // Frame 2: both end pinching (below end threshold) — should also generate taps
        let handsEnd = [
            makeHand(side: .left, pinch: 0.1, grab: 0.1),
            makeHand(side: .right, pinch: 0.2, grab: 0.2)
        ]
        let eventsEnd = detector.process(hands: handsEnd, timestamp: t1)

        // Should contain two pinchEnded and two tap events (quick pinches)
        let kinds = eventsEnd.map { $0.kind }
        let pinchEndedCount = kinds.filter { $0 == .pinchEnded }.count
        let tapCount = kinds.filter { $0 == .tap }.count
        #expect(pinchEndedCount == 2)
        #expect(tapCount == 2)
        let endSidesSet = Set(eventsEnd.map { $0.side })
        #expect(endSidesSet == Set([.left, .right]))
    }

    @Test("When one hand disappears, its active gestures are ended gracefully")
    func disappearingHandEndsState() async throws {
        var detector = HandGestureDetector()
        let t0: TimeInterval = 5.0
        let t1: TimeInterval = t0 + 0.2

        // Left hand pinching; right hand idle
        let hands = [
            makeHand(side: .left, pinch: 0.9, grab: 0.1),
            makeHand(side: .right, pinch: 0.1, grab: 0.1)
        ]
        _ = detector.process(hands: hands, timestamp: t0)

        // Next frame: left disappears entirely; only right is seen
        let onlyRight = [
            makeHand(side: .right, pinch: 0.1, grab: 0.1)
        ]
        let events = detector.process(hands: onlyRight, timestamp: t1)

        // We should get a pinchEnded for the missing left hand; no crash
        var hasLeftEnded = false
        for e in events {
            if e.side == .left && e.kind == .pinchEnded {
                hasLeftEnded = true
                break
            }
        }
        #expect(hasLeftEnded)
    }

    @Test("Tap counts are tracked independently per hand when both hands tap in quick succession")
    func independentTapCountingPerHand() async throws {
        var detector = HandGestureDetector()
        let t0: TimeInterval = 10.0
        let t1: TimeInterval = t0 + 0.1 // within tap window

        // Frame: both start and end quick pinches across two frames
        _ = detector.process(hands: [
            makeHand(side: .left, pinch: 0.9, grab: 0.0),
            makeHand(side: .right, pinch: 0.9, grab: 0.0)
        ], timestamp: t0)

        let eventsEnd = detector.process(hands: [
            makeHand(side: .left, pinch: 0.0, grab: 0.0),
            makeHand(side: .right, pinch: 0.0, grab: 0.0)
        ], timestamp: t1)

        // Expect one tap per side and tapCount == 1 for each
        let tapEvents = eventsEnd.filter { $0.kind == .tap }
        #expect(tapEvents.count == 2)
        let tapSidesSet = Set(tapEvents.map { $0.side })
        #expect(tapSidesSet == Set([.left, .right]))
        let tapCountsSet = Set(tapEvents.compactMap { $0.tapCount })
        #expect(tapCountsSet == Set([1]))
    }

    @Test("Multi-hand grab start/end produces events for both sides without interference")
    func multiHandGrabStartEnd() async throws {
        var detector = HandGestureDetector()
        let t0: TimeInterval = 20.0
        let t1: TimeInterval = t0 + 0.5

        // Both start grabbing
        let startEvents = detector.process(hands: [
            makeHand(side: .left, pinch: 0.0, grab: 0.9),
            makeHand(side: .right, pinch: 0.0, grab: 0.95)
        ], timestamp: t0)
        let startKinds = startEvents.map { $0.kind }
        #expect(startKinds.filter { $0 == .grabStarted }.count == 2)
        let startSides = Set(startEvents.map { $0.side })
        #expect(startSides == Set([.left, .right]))

        // Both stop grabbing
        let endEvents = detector.process(hands: [
            makeHand(side: .left, pinch: 0.0, grab: 0.2),
            makeHand(side: .right, pinch: 0.0, grab: 0.1)
        ], timestamp: t1)
        let endKinds = endEvents.map { $0.kind }
        #expect(endKinds.filter { $0 == .grabEnded }.count == 2)
        let endSides = Set(endEvents.map { $0.side })
        #expect(endSides == Set([.left, .right]))
    }
}
@MainActor
@Suite("HandGestureDetector additional behavior")
struct HandGestureDetectorAdditionalTests {

    private func makeHand(side: HandSide, pinch: CGFloat, grab: CGFloat) -> HandPose {
        let points: [VNHumanHandPoseObservation.JointName: CGPoint] = [
            .thumbTip: CGPoint(x: side == .left ? 0.3 : 0.7, y: 0.5),
            .indexTip: CGPoint(x: side == .left ? 0.32 : 0.68, y: 0.5),
            .wrist: CGPoint(x: side == .left ? 0.25 : 0.75, y: 0.2)
        ]
        return HandPose(
            side: side,
            points: points,
            pinchStrength: pinch,
            grabStrength: grab
        )
    }

    @Test("Pinch hysteresis: start only above start threshold, end only below end threshold")
    func pinchHysteresis() async throws {
        var detector = HandGestureDetector()
        let t: TimeInterval = 1.0

        // Slightly below start threshold: no start
        var events = detector.process(hands: [makeHand(side: .left, pinch: 0.71, grab: 0.0)], timestamp: t)
        #expect(events.isEmpty)

        // Cross start threshold
        events = detector.process(hands: [makeHand(side: .left, pinch: 0.72, grab: 0.0)], timestamp: t + 0.01)
        let started = events.first { $0.kind == .pinchStarted } != nil
        #expect(started)

        // Drop to a value between thresholds: still pinching, no end
        events = detector.process(hands: [makeHand(side: .left, pinch: 0.6, grab: 0.0)], timestamp: t + 0.02)
        #expect(events.isEmpty)

        // Finally below end threshold: end event
        events = detector.process(hands: [makeHand(side: .left, pinch: 0.48, grab: 0.0)], timestamp: t + 0.03)
        let ended = events.first { $0.kind == .pinchEnded } != nil
        #expect(ended)
    }

    @Test("Tap only when pinch duration <= tapMaxDuration")
    func tapRequiresShortPinch() async throws {
        var detector = HandGestureDetector()
        let t0: TimeInterval = 2.0
        let tLong: TimeInterval = t0 + 0.5 // exceeds default tapMaxDuration

        _ = detector.process(hands: [makeHand(side: .left, pinch: 0.9, grab: 0.0)], timestamp: t0)
        let events = detector.process(hands: [makeHand(side: .left, pinch: 0.0, grab: 0.0)], timestamp: tLong)

        // Should only get pinchEnded (no tap)
        let hasPinchEnded = events.first { $0.kind == .pinchEnded } != nil
        let hasTap = events.first { $0.kind == .tap } != nil
        #expect(hasPinchEnded)
        #expect(hasTap == false)
    }

    @Test("Tap count caps at maxTapCount across quick successive taps")
    func tapCountCapsAtMax() async throws {
        var detector = HandGestureDetector()
        let cfg = HandGestureDetector.Configuration.default
        let maxTapCount = cfg.maxTapCount
        var t: TimeInterval = 10.0

        // Perform 5 quick taps within gap window; maxTapCount is 3
        for _ in 0..<5 {
            _ = detector.process(hands: [makeHand(side: .left, pinch: 0.9, grab: 0.0)], timestamp: t)
            t += 0.05
            _ = detector.process(hands: [makeHand(side: .left, pinch: 0.0, grab: 0.0)], timestamp: t)
            let halfGap = cfg.tapMaxGap * 0.5
            t += min(0.05, halfGap)
        }

        // Final quick tap to check cap behavior
        _ = detector.process(hands: [makeHand(side: .left, pinch: 0.9, grab: 0.0)], timestamp: t)
        let finalEvents = detector.process(hands: [makeHand(side: .left, pinch: 0.0, grab: 0.0)], timestamp: t + 0.05)
        let tapKinds = finalEvents.map { $0.kind }
        let taps = tapKinds.filter { $0 == .tap }
        #expect(taps.count >= 1)
        let tapCounts = finalEvents.compactMap { $0.tapCount }
        let computedMaxCount = tapCounts.max() ?? 0
        #expect(computedMaxCount <= maxTapCount)
    }

    @Test("Grab end is emitted when grabbing hand disappears between frames")
    func grabEndWhenHandDisappears() async throws {
        var detector = HandGestureDetector()
        let t0: TimeInterval = 30.0
        let t1: TimeInterval = t0 + 0.1

        // Start grabbing
        _ = detector.process(hands: [makeHand(side: .right, pinch: 0.0, grab: 0.8)], timestamp: t0)

        // Next frame: no hands at all -> should emit grabEnded for right
        let events = detector.process(hands: [], timestamp: t1)
        var foundRightGrabEnded = false
        for e in events {
            if e.side == .right && e.kind == .grabEnded {
                foundRightGrabEnded = true
                break
            }
        }
        #expect(foundRightGrabEnded)
    }
}
