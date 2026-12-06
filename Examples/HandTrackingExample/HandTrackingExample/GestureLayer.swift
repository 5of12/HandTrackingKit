import HandTrackingKit
import SwiftUI

/// Draws the draggable, zoomable card and fading tap bursts.
struct GestureLayer: View {
    let gestures: GestureModel
    let frameSize: CGSize
    let mirrored: Bool

    var body: some View {
        GeometryReader { proxy in
            let mapper = AspectFillPointMapper(frameSize: frameSize, viewSize: proxy.size, mirrorX: mirrored)

            ZStack {
                card
                    .scaleEffect(gestures.cardScale)
                    .rotationEffect(.radians(gestures.cardRotation))
                    .position(frameSize == .zero
                              ? CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
                              : mapper.map(gestures.cardCenter))
                    .animation(.easeOut(duration: 0.08), value: gestures.cardScale)
                    .animation(.easeOut(duration: 0.08), value: gestures.cardRotation)

                TimelineView(.animation) { timeline in
                    Canvas { context, _ in
                        let now = ProcessInfo.processInfo.systemUptime
                        for burst in gestures.tapBursts {
                            let progress = min(max((now - burst.time) / GestureModel.burstLifetime, 0), 1)
                            let centre = mapper.map(burst.location)
                            let color: Color = burst.side == .left ? .cyan : .orange
                            for ring in 0..<burst.count {
                                let radius = 14 + 46 * progress + CGFloat(ring) * 12
                                context.stroke(
                                    Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius,
                                                           width: radius * 2, height: radius * 2)),
                                    with: .color(color.opacity(1 - progress)),
                                    lineWidth: 3
                                )
                            }
                            if burst.count > 1 {
                                context.draw(Text("×\(burst.count)").font(.title2.bold()).foregroundStyle(color.opacity(1 - progress)),
                                             at: CGPoint(x: centre.x, y: centre.y - 40 - 30 * progress))
                            }
                        }
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }

    private var card: some View {
        let highlight = gestures.isTwoHandActive || gestures.isDragging
        return RoundedRectangle(cornerRadius: 18)
            .fill(LinearGradient(colors: [.purple.opacity(0.85), .blue.opacity(0.85)],
                                 startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(
                RoundedRectangle(cornerRadius: 18)
                    .stroke(.white.opacity(highlight ? 0.95 : 0.4), lineWidth: highlight ? 4 : 2)
            )
            .overlay(
                VStack(spacing: 4) {
                    Image(systemName: "hand.pinch")
                        .font(.largeTitle)
                    Text(String(format: "%.2f×  %.0f°", gestures.cardScale,
                                gestures.cardRotation * 180 / .pi))
                        .font(.caption.monospacedDigit())
                }
                .foregroundStyle(.white)
            )
            .frame(width: 140, height: 140)
            .shadow(radius: 10)
    }
}
