import CoreGraphics
import Vision

/// Static joint topology helpers for drawing a hand skeleton.
public enum HandSkeletonLayout {
    /// Wrist-to-tip chains for thumb, index, middle, ring and little fingers.
    public static let boneChains: [[HandJoint]] = [
        [.wrist, .thumbCMC, .thumbMP, .thumbIP, .thumbTip],
        [.wrist, .indexMCP, .indexPIP, .indexDIP, .indexTip],
        [.wrist, .middleMCP, .middlePIP, .middleDIP, .middleTip],
        [.wrist, .ringMCP, .ringPIP, .ringDIP, .ringTip],
        [.wrist, .littleMCP, .littlePIP, .littleDIP, .littleTip],
    ]

    public static let fingertipJoints: [HandJoint] = [
        .thumbTip, .indexTip, .middleTip, .ringTip, .littleTip
    ]

    static let palmAnchors: [HandJoint] = [
        .wrist, .thumbCMC, .indexMCP, .middleMCP, .ringMCP, .littleMCP
    ]

    /// Average of the available palm anchor joints (needs at least two).
    public static func palmCenter(from points: HandJoints) -> CGPoint? {
        let available = palmAnchors.compactMap { points[$0] }
        guard available.count >= 2 else { return nil }

        let sum = available.reduce(CGPoint.zero) { partial, point in
            CGPoint(x: partial.x + point.x, y: partial.y + point.y)
        }
        return CGPoint(x: sum.x / CGFloat(available.count),
                       y: sum.y / CGFloat(available.count))
    }
}

/// Maps Vision-normalized points into a view showing the frame with
/// aspect-fill scaling (e.g. `AVLayerVideoGravity.resizeAspectFill`).
/// Output uses a top-left origin, matching SwiftUI, UIKit and flipped AppKit views.
public struct AspectFillPointMapper: Sendable {
    public let frameSize: CGSize
    public let viewSize: CGSize
    public let mirrorX: Bool

    /// - Parameters:
    ///   - frameSize: Size of the oriented frame passed to Vision.
    ///   - viewSize: Size of the view the frame is drawn into.
    ///   - mirrorX: `true` when the preview is mirrored (front camera).
    public init(frameSize: CGSize, viewSize: CGSize, mirrorX: Bool = false) {
        self.frameSize = frameSize
        self.viewSize = viewSize
        self.mirrorX = mirrorX
    }

    public func map(_ normalizedPoint: CGPoint) -> CGPoint {
        guard frameSize.width > 0, frameSize.height > 0,
              viewSize.width > 0, viewSize.height > 0 else {
            return .zero
        }

        let x = mirrorX ? 1.0 - normalizedPoint.x : normalizedPoint.x
        let scale = max(viewSize.width / frameSize.width, viewSize.height / frameSize.height)
        let drawnWidth = frameSize.width * scale
        let drawnHeight = frameSize.height * scale
        let offsetX = (viewSize.width - drawnWidth) * 0.5
        let offsetY = (viewSize.height - drawnHeight) * 0.5

        return CGPoint(x: x * drawnWidth + offsetX,
                       y: (1.0 - normalizedPoint.y) * drawnHeight + offsetY)
    }
}
