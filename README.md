# HandTrackingKit

Camera hand tracking for Apple platforms, built on the Vision framework. Extracted from MIDIVision by 5of12.

It gives you:

- `HandTracker`: runs Vision hand pose detection on a `CVPixelBuffer` and returns up to N hands, sorted left to right.
- `HandPose`: per-hand joints, a resolved left/right side, pinch strength, grab strength, pinch point and palm centre.
- `HandPoseProcessor`: an `actor` wrapper with `async` calls. It runs frames one at a time in order and does not drop any.
- `HandStrengthEstimator`: the pinch and grab heuristics, usable on any joint dictionary.
- `HandSkeletonLayout` and `AspectFillPointMapper`: bone chains for drawing, and mapping from Vision coordinates onto an aspect-fill camera preview.

Gesture recognition, MIDI, depth and UI are left to the app.

## Requirements

iOS 17, macOS 14 or visionOS 1. Swift 6 toolchain (Xcode 16 or later).

## Installation

In Xcode, choose **File > Add Package Dependencies…** and enter:

```
https://github.com/5of12/HandTrackingKit
```

Or in `Package.swift`:

```swift
.package(url: "https://github.com/5of12/HandTrackingKit", branch: "main")
```

## Usage

Call the tracker from your `AVCaptureVideoDataOutput` delegate queue:

```swift
import HandTrackingKit

let tracker = HandTracker(confidenceThreshold: 0.3, maximumHandCount: 2)

func captureOutput(_ output: AVCaptureOutput,
                   didOutput sampleBuffer: CMSampleBuffer,
                   from connection: AVCaptureConnection) {
    guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
    let hands = (try? tracker.detectHands(in: pixelBuffer, orientation: .up, mirrorX: true)) ?? []
    for hand in hands {
        print(hand.label, hand.pinchStrength, hand.grabStrength)
    }
}
```

Set `alwaysDiscardsLateVideoFrames = true` on the output so slow frames are dropped instead of queued.

Joint points are Vision-normalized: `0...1` on both axes with the origin at the bottom left. To draw them over an `AVCaptureVideoPreviewLayer` using `.resizeAspectFill`:

```swift
let mapper = AspectFillPointMapper(frameSize: bufferSize, viewSize: viewSize, mirrorX: true)
let screenPoint = mapper.map(hand.points[.indexTip]!)
```

`mirrorX` on `detectHands` only affects left-to-right ordering. Joint positions are never mirrored, so mirror them when drawing, as the mapper does.

If you prefer `async`/`await`:

```swift
let processor = HandPoseProcessor()
let hands = await processor.process(pixelBuffer: buffer, orientation: .up, mirrorX: true) ?? []
```

The actor runs calls one at a time in the order they arrive. It does not drop frames, so if you send it every camera frame, a backlog can build up. Skip new frames while a call is in flight, for example with a flag you set before calling and clear when it returns.

## Example app

`Examples/HandTrackingExample` is a SwiftUI app for iOS and macOS. It shows the front camera with a skeleton overlay and pinch/grab meters for each hand.

1. Open `Examples/HandTrackingExample/HandTrackingExample.xcodeproj`.
2. Select your development team under **Signing & Capabilities**.
3. Run on a Mac or an iPhone or iPad. The simulator has no camera.

The project is generated from `project.yml`. After changing it, run `xcodegen generate` in that folder.

## Tests

```bash
swift test
```

## License

MIT. See [LICENSE](LICENSE).
