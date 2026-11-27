import CoreGraphics
import Vision

/// Heuristic pinch and grab strength from 2D hand joints.
public enum HandStrengthEstimator {
    public static func pinchStrength(for points: HandJoints) -> CGFloat {
        guard let thumbTip = points[.thumbTip],
              let indexTip = points[.indexTip] else { return 0 }

        let candidates: [CGFloat] = [
            distanceBetween(thumbTip, indexTip),
            points[.thumbIP].map { distanceBetween($0, indexTip) },
            points[.indexDIP].map { distanceBetween(thumbTip, $0) },
            points[.indexPIP].map { distanceBetween(thumbTip, $0) }
        ].compactMap { $0 }

        let distance = candidates.min() ?? distanceBetween(thumbTip, indexTip)
        let span = referenceSpan(for: points) ?? 0.2
        let minDistance = span * 0.02
        let maxDistance = span * 0.32
        return normalizedStrength(distance: distance, minDistance: minDistance, maxDistance: maxDistance)
    }

    public static func grabStrength(for points: HandJoints) -> CGFloat {
        let straightAngle: CGFloat = 170
        let curledAngle: CGFloat = 60

        let fingers: [(mcp: HandJoint,
                       pip: HandJoint,
                       dip: HandJoint)] = [
            (.indexMCP, .indexPIP, .indexDIP),
            (.middleMCP, .middlePIP, .middleDIP),
            (.ringMCP, .ringPIP, .ringDIP),
            (.littleMCP, .littlePIP, .littleDIP)
        ]

        let fingerStrengths = fingers.compactMap { finger -> CGFloat? in
            guard let mcp = points[finger.mcp],
                  let pip = points[finger.pip],
                  let dip = points[finger.dip] else { return nil }
            let angle = angleDegrees(at: pip, a: mcp, b: dip)
            return normalizedStrength(angle: angle, straightAngle: straightAngle, curledAngle: curledAngle)
        }

        let thumbStrength: CGFloat? = {
            guard let ip = points[.thumbIP] else { return nil }
            let base = points[.thumbMP] ?? points[.thumbCMC]
            let tip = points[.thumbTip]
            guard let base, let tip else { return nil }
            let angle = angleDegrees(at: ip, a: base, b: tip)
            return normalizedStrength(angle: angle, straightAngle: 165, curledAngle: 50)
        }()

        var allStrengths = fingerStrengths
        if let thumbStrength {
            allStrengths.append(thumbStrength)
        }
        guard allStrengths.isEmpty == false else { return 0 }

        let sorted = allStrengths.sorted(by: >)
        let used = sorted.prefix(4)
        return used.reduce(0, +) / CGFloat(used.count)
    }

    public static func referenceSpan(for points: HandJoints) -> CGFloat? {
        let width: CGFloat? = {
            if let indexMCP = points[.indexMCP], let littleMCP = points[.littleMCP] {
                return distanceBetween(indexMCP, littleMCP)
            }
            if let indexMCP = points[.indexMCP], let ringMCP = points[.ringMCP] {
                return distanceBetween(indexMCP, ringMCP) * 1.1
            }
            return nil
        }()

        let length: CGFloat? = {
            if let middleMCP = points[.middleMCP], let wrist = points[.wrist] {
                return distanceBetween(middleMCP, wrist) * 1.4
            }
            return nil
        }()

        switch (width, length) {
        case let (w?, l?):
            return max(w, l)
        case let (w?, nil):
            return w
        case let (nil, l?):
            return l
        default:
            return nil
        }
    }

    static func normalizedStrength(distance: CGFloat,
                                               minDistance: CGFloat,
                                               maxDistance: CGFloat) -> CGFloat {
        guard maxDistance > minDistance else { return 0 }
        let t = (distance - minDistance) / (maxDistance - minDistance)
        return clamp01(1 - t)
    }

    static func normalizedStrength(angle: CGFloat,
                                               straightAngle: CGFloat,
                                               curledAngle: CGFloat) -> CGFloat {
        guard straightAngle > curledAngle else { return 0 }
        let t = (straightAngle - angle) / (straightAngle - curledAngle)
        return clamp01(t)
    }

    static func distanceBetween(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        let dx = a.x - b.x
        let dy = a.y - b.y
        return sqrt(dx * dx + dy * dy)
    }

    static func angleDegrees(at center: CGPoint, a: CGPoint, b: CGPoint) -> CGFloat {
        let v1 = CGVector(dx: a.x - center.x, dy: a.y - center.y)
        let v2 = CGVector(dx: b.x - center.x, dy: b.y - center.y)
        let dot = v1.dx * v2.dx + v1.dy * v2.dy
        let magnitude = sqrt(v1.dx * v1.dx + v1.dy * v1.dy) * sqrt(v2.dx * v2.dx + v2.dy * v2.dy)
        guard magnitude > 0 else { return 0 }
        let cosValue = max(-1, min(1, dot / magnitude))
        return acos(cosValue) * 180 / .pi
    }

    static func clamp01(_ value: CGFloat) -> CGFloat {
        min(max(value, 0), 1)
    }
}
