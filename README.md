# ExifCheck

ExifCheck is a SwiftUI app for inspecting image metadata. Select an image from files or the photo library, preview it, search through its metadata, and export a plain-text EXIF report.

## Features

- Open images from Finder or the system photo picker
- Preview the selected image
- Read common image metadata with ImageIO
- Display file size, dimensions, DPI, color model, EXIF, TIFF, GPS, IPTC, PNG, and JFIF fields
- Search metadata by key or value
- Copy selectable metadata values
- Export a text report with the share sheet

## Requirements

- Xcode with the macOS SDK used by the project
- macOS 26.4 or later for the current project settings

## Run The App

1. Open `ExifCheck.xcodeproj` in Xcode.
2. Select the `ExifCheck` scheme.
3. Select `My Mac` as the run destination.
4. Press Run.

The app asks for file or photo-library access only when you choose an image. Metadata is read locally on your Mac.

## Command-Line Build

For a local build without relying on the default DerivedData location:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
xcodebuild \
  -project ExifCheck.xcodeproj \
  -scheme ExifCheck \
  -destination 'platform=macOS' \
  -derivedDataPath ./DerivedData \
  build
```

If your Mac development signing certificate is not configured yet, Xcode may still run the app from the IDE after automatic signing is set up. For compile-only verification, signing can be disabled:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
xcodebuild \
  -project ExifCheck.xcodeproj \
  -scheme ExifCheck \
  -destination 'platform=macOS' \
  -derivedDataPath ./DerivedData \
  CODE_SIGNING_ALLOWED=NO \
  build
```

## Project Structure

- `ExifCheck/ExifCheckApp.swift` - app entry point
- `ExifCheck/ContentView.swift` - SwiftUI interface, image selection, search, and export
- `ExifCheck/ExifDataExtractor.swift` - ImageIO metadata extraction and formatting
- `ExifCheck/Assets.xcassets` - app icons and accent color

## Notes

- Some images do not contain EXIF metadata, or may have had metadata stripped by an editor or messaging app.
- GPS data is shown only when present in the image file.
- Local Xcode build output is ignored through `.gitignore`.
