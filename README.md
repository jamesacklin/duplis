# Duplis

Duplis is a SwiftUI still-camera app for frame matching: select an existing photo, align it over the live viewfinder, adjust its opacity, and capture a new photo without compositing the reference into the output.

## Requirements

- Xcode 15 or newer
- iOS 17 or newer
- A physical iPhone for live camera validation

Generate the project after changing `project.yml`:

```sh
xcodegen generate
```

Then open `Duplis.xcodeproj`, choose a signing team and unique bundle ID, and run on a physical iPhone. The iOS Simulator is useful for UI and unit tests but does not provide a usable camera capture device.

## User flow

1. Grant camera access and choose a reference photo from the system picker.
2. The reference starts at 50% opacity. Swipe upward for more opacity and downward for less; the range is clamped from 10% to 90%.
3. Pinch to zoom, tap to focus/expose, and use the flash, timer, grid, aspect, lens zoom, exposure, and camera-switch controls when supported by the device.
4. Press the shutter. The app saves the `AVCapturePhotoOutput` image directly; the SwiftUI reference overlay is not part of the capture pipeline.

## Verification checklist

- Verify a reference image begins at 50%, can reach but not exceed 10% and 90%, and is still selected after capture.
- Compare a saved image with its viewfinder composition in portrait and both landscape orientations; confirm that no overlay/UI pixels occur in the saved photo.
- Test the front camera, every supported zoom preset, flash modes, focus/exposure point, exposure compensation, timer, grid, and every aspect option.
- Test limited Photos access, denied camera/add-only permission, background/foreground transitions, call/interruption recovery, rotation, and a media-services reset where practical.
- Run `xcodebuild -project Duplis.xcodeproj -scheme Duplis -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 17 Pro' test` before shipping.

## Release handoff

The project contains camera and Photos usage descriptions plus a privacy manifest for its persisted grid preference. Before TestFlight, set your Apple Developer team and production bundle identifier, add the final app icon/screenshots, complete App Store privacy answers, validate the checklist on real hardware, archive, and upload through Xcode.
