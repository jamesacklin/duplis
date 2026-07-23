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

Then open `Duplis.xcodeproj` and run on a physical iPhone. The checked-in project uses automatic signing for Apple Developer team `FTFY9QQ2XQ` and bundle identifier `com.duplis.camera`. Change both in `project.yml` and regenerate if the app will ship from a different team or App Store Connect record. The iOS Simulator is useful for UI and unit tests but does not provide a usable camera capture device.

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

## TestFlight build

The shared `Duplis` scheme archives the Release configuration and uses automatic signing. The app includes its camera and Photos usage descriptions, encryption declaration, privacy manifest, category, and final app icon.

To make an archive in Xcode:

1. Open `Duplis.xcodeproj`.
2. Select the `Duplis` scheme and `Any iOS Device (arm64)`.
3. Choose **Product → Archive**.
4. In Organizer, choose **Distribute App → App Store Connect → Upload**.

The same archive and App Store Connect-signed IPA can be produced from Terminal:

```sh
xcodebuild \
  -project Duplis.xcodeproj \
  -scheme Duplis \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath build/Duplis.xcarchive \
  -allowProvisioningUpdates \
  archive

xcodebuild \
  -exportArchive \
  -archivePath build/Duplis.xcarchive \
  -exportOptionsPlist ExportOptions-TestFlight.plist \
  -exportPath build/TestFlight \
  -allowProvisioningUpdates
```

Before a second upload of version `1.0.0`, increment `CURRENT_PROJECT_VERSION` in `project.yml` and regenerate the project. App Store Connect still requires the app record, screenshots, privacy answers, age rating, and tester configuration; those are account metadata rather than Xcode build inputs.
