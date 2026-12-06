import HandTrackingKit
import SwiftUI

struct ContentView: View {
    @State private var camera = CameraModel()

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            switch camera.status {
            case .denied:
                message("Camera access is off. Allow it in Settings to track hands.")
            case .unavailable:
                message("No camera is available.")
            case .idle, .running:
                CameraPreview(session: camera.session, mirrored: camera.isMirrored)
                    .ignoresSafeArea()
                GestureLayer(gestures: camera.gestures,
                             frameSize: camera.frameSize,
                             mirrored: camera.isMirrored)
                    .ignoresSafeArea()
                HandOverlay(hands: camera.hands,
                            frameSize: camera.frameSize,
                            mirrored: camera.isMirrored)
                    .ignoresSafeArea()
                VStack {
                    HStack {
                        Text(camera.gestures.lastEvent)
                            .font(.callout.weight(.medium))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(.black.opacity(0.55), in: Capsule())
                        Button("Reset card") { camera.gestures.reset() }
                            .buttonStyle(.borderedProminent)
                    }
                    .padding()
                    Spacer()
                    HandStats(hands: camera.hands, grabbing: camera.gestures.grabbingSides)
                }
            }
        }
        .task { await camera.start() }
        .onDisappear { camera.stop() }
    }

    private func message(_ text: String) -> some View {
        Text(text)
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .padding()
    }
}

/// Draws each hand's skeleton, fingertips and pinch point.
struct HandOverlay: View {
    let hands: [HandPose]
    let frameSize: CGSize
    let mirrored: Bool

    var body: some View {
        Canvas { context, size in
            let mapper = AspectFillPointMapper(frameSize: frameSize, viewSize: size, mirrorX: mirrored)

            for hand in hands {
                let color: Color = hand.side == .left ? .cyan : .orange

                for chain in HandSkeletonLayout.boneChains {
                    var path = Path()
                    var started = false
                    for joint in chain {
                        guard let point = hand.points[joint] else { started = false; continue }
                        let mapped = mapper.map(point)
                        if started { path.addLine(to: mapped) } else { path.move(to: mapped); started = true }
                    }
                    context.stroke(path, with: .color(color.opacity(0.8)),
                                   style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                }

                for (joint, point) in hand.points {
                    let isTip = HandSkeletonLayout.fingertipJoints.contains(joint)
                    let radius: CGFloat = isTip ? 6 : 3.5
                    let centre = mapper.map(point)
                    context.fill(Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius,
                                                         width: radius * 2, height: radius * 2)),
                                 with: .color(isTip ? .white : color))
                }

                if let pinch = hand.pinchPoint {
                    let centre = mapper.map(pinch)
                    let radius = 6 + 18 * hand.pinchStrength
                    context.stroke(Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius,
                                                           width: radius * 2, height: radius * 2)),
                                   with: .color(.yellow.opacity(0.3 + 0.7 * hand.pinchStrength)),
                                   lineWidth: 2)
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// Pinch and grab readouts for each tracked hand.
struct HandStats: View {
    let hands: [HandPose]
    var grabbing: Set<HandSide> = []

    var body: some View {
        HStack(spacing: 12) {
            if hands.isEmpty {
                Text("Show your hands to the camera")
            }
            ForEach(hands) { hand in
                VStack(alignment: .leading, spacing: 4) {
                    Text(grabbing.contains(hand.side) ? "\(hand.label) · grab" : hand.label)
                        .font(.headline)
                    meter("Pinch", hand.pinchStrength)
                    meter("Grab", hand.grabStrength)
                }
                .frame(width: 150)
            }
        }
        .font(.caption.monospacedDigit())
        .foregroundStyle(.white)
        .padding(12)
        .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 12))
        .padding()
    }

    private func meter(_ title: String, _ value: CGFloat) -> some View {
        HStack {
            Text(title).frame(width: 40, alignment: .leading)
            ProgressView(value: Double(value))
            Text(value, format: .number.precision(.fractionLength(2)))
        }
    }
}
