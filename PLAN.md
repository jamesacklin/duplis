# Duplis iOS Camera — Implementation Plan

## Product goal

Build a native Swift camera app that helps a user reproduce an earlier composition. The user chooses an existing photo, sees it aligned over the live viewfinder at 50% opacity, and adjusts that opacity from 10% to 90% with an up/down swipe. The reference image is a preview-only layer and must never appear in the captured photo.

## Assumptions and scope

- Native iPhone app using SwiftUI and AVFoundation.
- Deployment target: iOS 17 or newer.
- Still-photo capture is the initial product scope.
- The initial release supports the normal controls available to third-party still-camera apps: rear/front camera switching, physical lens selection where available, pinch zoom, tap focus, exposure-point selection, exposure compensation, flash, timer, grid, and aspect-ratio selection.
- Device-managed computational photography remains enabled where AVFoundation supports it. Some first-party Camera features—such as Apple's exact Night mode, Portrait processing, Photographic Styles, and ProRAW availability—vary by hardware and are not all exposed identically to third-party apps.
- Reference photos come from the user's Photos library. Limited-library permission must work correctly.
- The app is portrait-first, but the camera, overlay, controls, and saved-image orientation must also behave correctly in landscape.

## Core experience

1. On first launch, explain why camera and photo-library access are needed, then request permissions.
2. Open directly into the camera.
3. Let the user tap the reference-photo button or the recent-photo thumbnail and choose a photo with `PhotosPicker`.
4. Display the selected image over the live viewfinder:
   - initial opacity: 50%;
   - minimum: 10%;
   - maximum: 90%;
   - swipe up to increase opacity and down to decrease it;
   - show a temporary percentage HUD while the gesture is active;
   - offer a clear/hide button without forgetting the selected image.
5. Preserve normal camera gestures:
   - pinch horizontally/diagonally to zoom;
   - tap to set focus and exposure point;
   - use the explicit sun/exposure control after tapping, avoiding a conflict with the vertical overlay-opacity gesture.
6. Capture with the shutter button. Flash only the preview and play/honor the system shutter behavior.
7. Save the sensor output to Photos and update the recent-photo thumbnail.
8. Keep the reference overlay visible for the next shot so the user can take a sequence of matched photos.

## Interaction and visual design

### Viewfinder

- Full-bleed live preview with a restrained black camera chrome.
- Top controls: flash, timer, grid, aspect ratio, and settings/overflow.
- Bottom controls: reference photo, shutter, camera switch.
- Lens selector above the shutter: values such as `0.5`, `1`, `2`, and `5`, populated from the device rather than hard-coded.
- Focus indicator animates at the tap location. A nearby exposure control shows the current exposure bias.
- Zoom level appears briefly during pinch and remains visible when it differs from the default.

### Overlay behavior

- Render the reference image in SwiftUI above `AVCaptureVideoPreviewLayer`, never into the capture pipeline.
- Match the selected capture aspect ratio and the preview's aspect-fill crop so the same subject coordinates line up as closely as possible.
- Normalize the photo's EXIF orientation before display.
- Dim or remove overlay controls during capture, but do not alter the actual reference selection.
- Vertical drag changes opacity continuously. At gesture start, retain the current value; map roughly 300 points of vertical travel across the 10%–90% range and clamp the result.
- Use upward movement for higher opacity and downward movement for lower opacity.
- Accessibility alternatives:
  - expose opacity as an adjustable VoiceOver control;
  - provide decrease/increase actions in 10% steps;
  - announce the final percentage;
  - ensure all controls have labels and adequate hit targets.

### Gesture conflict rules

- One-finger tap: focus/exposure point.
- One-finger vertical drag: overlay opacity, only when a reference is selected and the drag passes a small vertical-intent threshold.
- Two-finger pinch: zoom.
- Exposure compensation: explicit on-screen slider/control after focus selection.
- Gestures should be simultaneous only when they cannot change the same state; once a vertical opacity gesture begins, suppress focus taps until it ends.

## Camera feature set

### Capture and device controls

- Configure `AVCaptureSession` with `.photo` preset and `AVCapturePhotoOutput`.
- Prefer the back virtual camera appropriate to the hardware; discover constituent lenses dynamically.
- Allow front/back switching while preserving safe defaults for zoom and exposure.
- Enable high-resolution capture and quality prioritization.
- Support HEIF when available, with JPEG fallback.
- Use the device's supported stabilization, responsive capture, and quality features conditionally.
- Map preview orientation and mirroring to the photo output connection.
- Never generate the saved photo by screenshotting or compositing the view hierarchy.

### Focus, exposure, and zoom

- Tap to set `focusPointOfInterest` and `exposurePointOfInterest`.
- Prefer continuous autofocus/auto-exposure after the initial point selection when supported.
- Support exposure bias across the device-reported min/max range.
- Clamp zoom to the active device's supported range and present sensible UX limits; allow controlled handoff between physical lenses.
- Observe lens/zoom changes so the displayed value stays accurate.

### Common still-camera controls

- Flash: off, auto, on, based on output/device support.
- Timer: off, 3 seconds, 10 seconds with visible countdown and cancellation.
- Grid: rule-of-thirds overlay, persisted in app settings.
- Aspect ratio: 4:3, 16:9, and square. Capture the full-resolution source, then apply a non-destructive crop for the saved output according to the selected framing.
- Camera switch: rear/front with correct preview mirroring and saved-photo orientation.
- Volume-button shutter if feasible with public APIs and App Store-safe behavior; otherwise omit rather than intercept private/system events.
- Respect silent/accessibility settings and avoid private APIs.

## Technical architecture

### App layers

```text
DuplisApp
└── CameraScreen (SwiftUI composition and controls)
    ├── CameraPreview (UIViewRepresentable)
    │   └── AVCaptureVideoPreviewLayer
    ├── ReferenceOverlayView (SwiftUI image only)
    ├── CameraControlsView
    └── CameraModel (@Observable, main-actor UI state)
        ├── CameraService (session/device/capture coordination)
        ├── PhotoLibraryService (selection and saving)
        └── AppSettings (persisted grid/aspect preferences)
```

### Concurrency and ownership

- Keep UI-observable state on the main actor.
- Isolate capture-session configuration and device locking from the main thread using a dedicated serial executor/queue or actor-compatible wrapper.
- Make session transitions explicit: unauthorized, configuring, ready, running, interrupted, failed.
- Start the session when the scene becomes active and stop it when inactive/backgrounded.
- Handle interruptions, media-services resets, unavailable cameras, permission changes, and capture errors with recoverable UI.
- Retain each `AVCapturePhotoCaptureDelegate` processor until its capture callback completes.

### Suggested project structure

```text
Duplis/
├── App/
│   ├── DuplisApp.swift
│   └── AppSettings.swift
├── Camera/
│   ├── CameraModel.swift
│   ├── CameraService.swift
│   ├── CameraPreview.swift
│   ├── PhotoCaptureProcessor.swift
│   └── CameraTypes.swift
├── PhotoLibrary/
│   └── PhotoLibraryService.swift
├── Features/Camera/
│   ├── CameraScreen.swift
│   ├── CameraControlsView.swift
│   ├── ReferenceOverlayView.swift
│   ├── FocusIndicatorView.swift
│   └── OpacityHUD.swift
├── Utilities/
│   ├── ImageOrientation.swift
│   └── AspectCrop.swift
├── Resources/
│   ├── Assets.xcassets
│   └── Localizable.xcstrings
└── Tests/
    ├── OverlayOpacityTests.swift
    ├── AspectCropTests.swift
    └── CameraModelTests.swift
```

## Privacy and permissions

- Add clear usage descriptions for:
  - `NSCameraUsageDescription`;
  - `NSPhotoLibraryUsageDescription`;
  - `NSPhotoLibraryAddUsageDescription`.
- Use `PhotosPicker` for reference selection so the app does not require broad library access merely to pick one image.
- Request add-only Photos authorization when saving, where appropriate.
- Store no copy of the selected reference beyond normal in-memory/app-state needs unless the user explicitly opts into persistence.
- Provide useful denied/restricted states with a Settings deep link.

## Implementation phases

### Phase 1 — Project foundation

- Create the Xcode project, app target, unit-test target, assets, privacy strings, and minimum deployment settings.
- Add camera/session state models and a preview layer.
- Verify live preview, lifecycle handling, and permission states on a real device.

### Phase 2 — Reference overlay

- Add `PhotosPicker`, image loading, orientation normalization, and reference state.
- Implement aspect-matched overlay rendering.
- Add vertical opacity gesture, 10%–90% clamping, 50% initial state, HUD, hide/show, clear, and accessibility actions.
- Verify that overlay pixels never enter capture data.

### Phase 3 — Reliable photo capture

- Implement `AVCapturePhotoOutput`, orientation/mirroring, HEIF/JPEG settings, save-to-Photos flow, errors, and recent thumbnail.
- Add capture animation and prevent double captures while a shot is in flight.
- Confirm the saved file contains only the camera image.

### Phase 4 — Standard camera controls

- Add tap focus/exposure, exposure compensation, pinch zoom, device/lens selection, flash, camera switching, timer, grid, and aspect ratios.
- Populate capabilities from the active device and hide/disable unsupported controls.
- Persist user preferences that should survive launch.

### Phase 5 — Robustness and polish

- Handle rotation, foreground/background transitions, interruptions, thermal/system pressure, media-service resets, and library permission changes.
- Add haptics, VoiceOver support, Dynamic Type-safe controls, reduced-motion behavior, and localization scaffolding.
- Profile startup, preview smoothness, memory use for large reference photos, and capture latency.

### Phase 6 — Validation and release

- Run unit tests and UI tests.
- Test on at least one single/dual-camera device and one multi-lens Pro device, plus front camera.
- Test limited Photos access, denied permissions, no flash, different image orientations/aspect ratios, rapid repeated captures, incoming-call interruption, and rotation.
- Complete privacy manifest/app privacy answers, icons, screenshots, and TestFlight build.

## Test strategy

### Unit tests

- Opacity begins at 0.5 and always clamps to 0.1...0.9.
- Upward drag increases and downward drag decreases opacity.
- Gesture updates are based on the gesture-start value, preventing jumps.
- Crop calculations match 4:3, 16:9, and square viewfinder framing.
- Zoom and exposure values clamp to reported device ranges.
- Capability-driven controls produce valid capture settings.

### UI tests

- Pick a reference, adjust opacity, hide/show it, clear it, and replace it.
- Tap focus without unintentionally changing opacity.
- Pinch zoom while the overlay is present.
- Capture and confirm the overlay remains selected afterward.
- Exercise timer, flash menu, aspect ratio, lens selection, and camera switching.
- Verify denied-permission recovery paths.

### Real-device visual verification

- Use a high-contrast reference containing marks near all four edges.
- Align it at 50%, capture, and compare the saved photo against the live composition.
- Inspect saved pixels and metadata to confirm no overlay or UI is composited.
- Repeat in portrait, both landscapes, front-camera mirrored preview, and each aspect ratio.

## Acceptance criteria

- A user can select a previously taken photo and see it over the live camera preview.
- Every newly selected reference starts at exactly 50% opacity.
- A vertical swipe changes opacity smoothly, upward for more and downward for less, never below 10% or above 90%.
- Pinch zoom, tap focus, exposure adjustment, lens selection, flash, timer, grid, aspect ratio, and front/rear switching work when supported by the device.
- The overlay remains aligned with the chosen viewfinder crop through rotation and lens changes.
- The captured and saved image contains no pixels from the overlay or any camera UI.
- Permission denial, camera interruption, and save failure produce understandable, recoverable states.
- The main capture flow is usable with VoiceOver.
- Automated tests cover opacity math, cropping, control clamping, and core UI flows; real-device tests pass before release.

## Key risks and mitigations

- **Preview/capture framing mismatch:** use one shared aspect/crop model for preview, reference overlay, and final crop; validate with edge markers on real hardware.
- **Gesture collisions:** reserve vertical one-finger movement for opacity only when a reference exists, keep exposure on an explicit control, and use intent thresholds.
- **Hardware variability:** query every capability and range at runtime; never assume a lens, flash, format, or feature exists.
- **Large Photos assets:** request a display-sized image for the overlay and release superseded images promptly.
- **AVFoundation threading errors:** serialize all session/device mutations and keep UI updates on the main actor.
- **First-party feature parity expectations:** document that unsupported Apple Camera modes are outside public third-party APIs while using available automatic capture quality features.

## First build milestone

The first demonstrable build should run on a real iPhone and complete this loop: grant permissions → see live preview → select a library photo → adjust its opacity from 10% to 90% → pinch to zoom/tap to focus → capture → open the saved image and verify the reference overlay is absent.
