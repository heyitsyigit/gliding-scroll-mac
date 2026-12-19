# Gliding Scroll: Smooth Scrolling for Mouse on Mac

Free, open source smooth scrolling for ordinary mouse wheels on macOS.

A notched wheel makes macOS jump from line to line. Gliding Scroll replaces each
notch with a short pixel-by-pixel glide, drawn at your display's refresh rate.
Trackpads and the Magic Mouse are left alone.

## Features

- Adjustable step size, smoothness and acceleration
- Follows the refresh rate of the display under the pointer
- Shift + wheel scrolls horizontally
- Wheel events with Command, Control or Option pass through, so zooming works as usual
- Optional: Control + wheel zooms as on Windows, in apps whose Zoom In and Zoom Out menu commands use ⌘+ and ⌘-
- Can be disabled while a chosen app is in front
- No network access, no analytics

## Install

Requires macOS 14 or later. The download is for Apple Silicon Macs; on an Intel
Mac, [build from source](#build-from-source).

1. Download the `.zip` from the
   [latest release](https://github.com/heyitsyigit/gliding-scroll-mac/releases/latest),
   unzip it and move **Gliding Scroll** to your Applications folder.
2. Open the app. It is not notarized by Apple, so macOS blocks it the first
   time. Go to **System Settings → Privacy & Security**, scroll down and click
   **Open Anyway**.
3. Allow **Gliding Scroll** in **System Settings → Privacy & Security →
   Accessibility**. It needs this to read and replace wheel events.

The app has no window: look for the mouse icon in the menu bar. It is dimmed
until access is granted. Choose **Launch at Login** there to start it
automatically.

Quit other scroll smoothing tools first; they compete for the same events.

### Update

Quit the app and replace it in Applications with the new version. You may have
to remove it from the Accessibility list and add it again.

### Uninstall

Turn off **Launch at Login**, quit the app and delete it from Applications.

## Build from source

Requires Xcode 16 or later.

```sh
git clone https://github.com/heyitsyigit/gliding-scroll-mac.git
cd gliding-scroll-mac
./scripts/build-app.sh
mv "dist/Gliding Scroll.app" /Applications/
```

Builds are ad-hoc signed by default, so macOS may ask for Accessibility access
again after each rebuild. Set `SIGN_IDENTITY` to a code signing certificate to
avoid this.

## Test

```sh
swift test
```

## License

[MIT](LICENSE)
