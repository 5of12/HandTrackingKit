import CoreGraphics
import Testing
import Vision
@testable import HandTrackingKit

@Suite("Hand strength estimation")
struct HandStrengthEstimatorTests {
    @Test("Distance normalization clamps to one below minimum")
    func normalizedDistanceStrengthClampsHigh() {
        let value = HandStrengthEstimator.normalizedStrength(distance: 0.01, minDistance: 0.02, maxDistance: 0.2)
        #expect(abs(value - 1.0) < 0.0001)
    }

    @Test("Distance normalization clamps to zero above maximum")
    func normalizedDistanceStrengthClampsLow() {
        let value = HandStrengthEstimator.normalizedStrength(distance: 0.25, minDistance: 0.02, maxDistance: 0.2)
        #expect(abs(value - 0.0) < 0.0001)
    }

    @Test("Angle normalization maps curled and straight endpoints")
    func normalizedAngleStrengthEndpoints() {
        let curled = HandStrengthEstimator.normalizedStrength(angle: 60, straightAngle: 170, curledAngle: 60)
        let straight = HandStrengthEstimator.normalizedStrength(angle: 170, straightAngle: 170, curledAngle: 60)
        #expect(abs(curled - 1.0) < 0.0001)
        #expect(abs(straight - 0.0) < 0.0001)
    }

    @Test("Pinch strength is high when thumb and index are close")
    func pinchStrengthHighForCloseFingers() {
        let points: [VNHumanHandPoseObservation.JointName: CGPoint] = [
            .thumbTip: CGPoint(x: 0.50, y: 0.50),
            .thumbIP: CGPoint(x: 0.49, y: 0.49),
            .indexTip: CGPoint(x: 0.51, y: 0.50),
            .indexDIP: CGPoint(x: 0.515, y: 0.495),
            .indexPIP: CGPoint(x: 0.52, y: 0.48),
            .indexMCP: CGPoint(x: 0.55, y: 0.42),
            .littleMCP: CGPoint(x: 0.70, y: 0.42),
            .wrist: CGPoint(x: 0.55, y: 0.30),
            .middleMCP: CGPoint(x: 0.60, y: 0.43)
        ]

        let strength = HandStrengthEstimator.pinchStrength(for: points)
        #expect(strength > 0.85)
    }

    @Test("Pinch strength is low when thumb and index are far")
    func pinchStrengthLowForFarFingers() {
        let points: [VNHumanHandPoseObservation.JointName: CGPoint] = [
            .thumbTip: CGPoint(x: 0.20, y: 0.50),
            .thumbIP: CGPoint(x: 0.21, y: 0.49),
            .indexTip: CGPoint(x: 0.80, y: 0.50),
            .indexDIP: CGPoint(x: 0.79, y: 0.49),
            .indexPIP: CGPoint(x: 0.78, y: 0.48),
            .indexMCP: CGPoint(x: 0.55, y: 0.42),
            .littleMCP: CGPoint(x: 0.70, y: 0.42),
            .wrist: CGPoint(x: 0.55, y: 0.30),
            .middleMCP: CGPoint(x: 0.60, y: 0.43)
        ]

        let strength = HandStrengthEstimator.pinchStrength(for: points)
        #expect(strength < 0.05)
    }

    @Test("Grab strength is high for strongly curled joints")
    func grabStrengthHighForCurledConfiguration() {
        let points: [VNHumanHandPoseObservation.JointName: CGPoint] = [
            .indexMCP: CGPoint(x: 0.35, y: 0.40), .indexPIP: CGPoint(x: 0.35, y: 0.50), .indexDIP: CGPoint(x: 0.35, y: 0.40),
            .middleMCP: CGPoint(x: 0.45, y: 0.40), .middlePIP: CGPoint(x: 0.45, y: 0.50), .middleDIP: CGPoint(x: 0.45, y: 0.40),
            .ringMCP: CGPoint(x: 0.55, y: 0.40), .ringPIP: CGPoint(x: 0.55, y: 0.50), .ringDIP: CGPoint(x: 0.55, y: 0.40),
            .littleMCP: CGPoint(x: 0.65, y: 0.40), .littlePIP: CGPoint(x: 0.65, y: 0.50), .littleDIP: CGPoint(x: 0.65, y: 0.40),
            .thumbMP: CGPoint(x: 0.30, y: 0.45), .thumbIP: CGPoint(x: 0.35, y: 0.50), .thumbTip: CGPoint(x: 0.30, y: 0.45)
        ]

        let strength = HandStrengthEstimator.grabStrength(for: points)
        #expect(strength > 0.8)
    }

    @Test("Grab strength is low for extended joints")
    func grabStrengthLowForExtendedConfiguration() {
        let points: [VNHumanHandPoseObservation.JointName: CGPoint] = [
            .indexMCP: CGPoint(x: 0.35, y: 0.40), .indexPIP: CGPoint(x: 0.35, y: 0.50), .indexDIP: CGPoint(x: 0.35, y: 0.60),
            .middleMCP: CGPoint(x: 0.45, y: 0.40), .middlePIP: CGPoint(x: 0.45, y: 0.50), .middleDIP: CGPoint(x: 0.45, y: 0.60),
            .ringMCP: CGPoint(x: 0.55, y: 0.40), .ringPIP: CGPoint(x: 0.55, y: 0.50), .ringDIP: CGPoint(x: 0.55, y: 0.60),
            .littleMCP: CGPoint(x: 0.65, y: 0.40), .littlePIP: CGPoint(x: 0.65, y: 0.50), .littleDIP: CGPoint(x: 0.65, y: 0.60),
            .thumbMP: CGPoint(x: 0.30, y: 0.45), .thumbIP: CGPoint(x: 0.35, y: 0.50), .thumbTip: CGPoint(x: 0.40, y: 0.55)
        ]

        let strength = HandStrengthEstimator.grabStrength(for: points)
        #expect(strength < 0.2)
    }
}
