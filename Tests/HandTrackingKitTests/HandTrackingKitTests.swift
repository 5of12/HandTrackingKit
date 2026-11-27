import CoreGraphics
import CoreVideo
import Testing
import Vision
@testable import HandTrackingKit

@Suite("Skeleton layout and mapping")
struct LayoutAndMappingTests {
    @Test("Aspect-fill mapper maps centre to centre")
    func mapperCentre() {
        let mapper = AspectFillPointMapper(frameSize: CGSize(width: 640, height: 480),
                                           viewSize: CGSize(width: 1280, height: 720))
        let mapped = mapper.map(CGPoint(x: 0.5, y: 0.5))
        #expect(abs(mapped.x - 640) < 0.001)
        #expect(abs(mapped.y - 360) < 0.001)
    }

    @Test("Aspect-fill mapper flips y to a top-left origin")
    func mapperFlipsY() {
        let mapper = AspectFillPointMapper(frameSize: CGSize(width: 100, height: 100),
                                           viewSize: CGSize(width: 100, height: 100))
        let top = mapper.map(CGPoint(x: 0, y: 1))
        #expect(top == CGPoint(x: 0, y: 0))
    }

    @Test("Aspect-fill mapper mirrors x when requested")
    func mapperMirrors() {
        let mapper = AspectFillPointMapper(frameSize: CGSize(width: 100, height: 100),
                                           viewSize: CGSize(width: 100, height: 100),
                                           mirrorX: true)
        #expect(abs(mapper.map(CGPoint(x: 0.25, y: 0.5)).x - 75) < 0.001)
    }

    @Test("Aspect-fill mapper crops the overflowing axis")
    func mapperCrops() {
        // 4:3 frame into a square view: width overflows by 1/3 of the view.
        let mapper = AspectFillPointMapper(frameSize: CGSize(width: 400, height: 300),
                                           viewSize: CGSize(width: 300, height: 300))
        #expect(abs(mapper.map(CGPoint(x: 0, y: 0.5)).x - (-50)) < 0.001)
    }

    @Test("Palm centre averages available anchors")
    func palmCentre() {
        let points: HandJoints = [
            .wrist: CGPoint(x: 0.5, y: 0.1),
            .indexMCP: CGPoint(x: 0.6, y: 0.3),
            .middleMCP: CGPoint(x: 0.5, y: 0.35),
            .ringMCP: CGPoint(x: 0.4, y: 0.3)
        ]
        let centre = HandSkeletonLayout.palmCenter(from: points)
        #expect(centre != nil)
        #expect(abs((centre?.x ?? 0) - 0.5) < 0.001)
    }

    @Test("Palm centre needs at least two anchors")
    func palmCentreNeedsTwo() {
        #expect(HandSkeletonLayout.palmCenter(from: [.wrist: .zero]) == nil)
    }
}

@Suite("Pose derivation")
struct PoseDerivationTests {
    @Test("Chirality from Vision wins over position")
    func chiralityWins() {
        let poses = HandTracker.poses(from: [
            HandSkeleton(sideHint: .right, wristX: 0.1, joints: [:]),
            HandSkeleton(sideHint: .left, wristX: 0.9, joints: [:])
        ])
        #expect(poses.map(\.side) == [.right, .left])
    }

    @Test("Missing chirality falls back to left-to-right order")
    func fallbackOrder() {
        let poses = HandTracker.poses(from: [
            HandSkeleton(sideHint: nil, wristX: 0.1, joints: [:]),
            HandSkeleton(sideHint: nil, wristX: 0.9, joints: [:])
        ])
        #expect(poses.map(\.side) == [.left, .right])
        #expect(poses.map(\.label) == ["Left Hand", "Right Hand"])
    }

    @Test("Pinch point is the thumb-index midpoint")
    func pinchPoint() throws {
        let pose = HandPose(side: .left,
                            points: [.thumbTip: CGPoint(x: 0.2, y: 0.4), .indexTip: CGPoint(x: 0.4, y: 0.6)],
                            pinchStrength: 0, grabStrength: 0)
        let point = try #require(pose.pinchPoint)
        #expect(abs(point.x - 0.3) < 0.0001)
        #expect(abs(point.y - 0.5) < 0.0001)
    }
}

@Suite("Vision integration")
struct VisionIntegrationTests {
    private func blankBuffer() throws -> CVPixelBuffer {
        var buffer: CVPixelBuffer?
        let status = CVPixelBufferCreate(kCFAllocatorDefault, 320, 240,
                                         kCVPixelFormatType_32BGRA, nil, &buffer)
        try #require(status == kCVReturnSuccess)
        return try #require(buffer)
    }

    @Test("Blank frame yields no hands")
    func blankFrame() throws {
        let hands = try HandTracker().detectHands(in: blankBuffer())
        #expect(hands.isEmpty)
    }

    @Test("Async processor returns an empty result for a blank frame")
    func asyncProcessor() async throws {
        let processor = HandPoseProcessor()
        let buffer = try blankBuffer()
        let hands = await processor.process(pixelBuffer: buffer, orientation: .up, mirrorX: false)
        #expect(hands?.isEmpty == true)
    }
}
