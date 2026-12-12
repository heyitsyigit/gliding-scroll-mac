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
- Can be disabled while a chosen app is in front
- No network access, no analytics

## Install

Requires macOS 14 or later and Xcode 16 or later.

1. Download and build the app:

   ```sh
   git clone https://github.com/heyitsyigit/gliding-scroll-mac.git
   cd gliding-scroll-mac
   ./scripts/build-app.sh
   ```

2. Move it to your Applications folder and open it:

   ```sh
   mv "dist/Gliding Scroll.app" /Applications/
   open "/Applications/Gliding Scroll.app"
   ```

3. Allow **Gliding Scroll** in **System Settings → Privacy & Security →
   Accessibility**. It needs this to read and replace wheel events.

The app has no window: look for the mouse icon in the menu bar. It is dimmed
until access is granted. Choose **Launch at Login** there to start it
automatically.

Quit other scroll smoothing tools first; they compete for the same events.

### Update

Quit the app and delete it from Applications, run `git pull`, then repeat the
steps above. Builds are ad-hoc signed by default, so you may have to remove
the app from the Accessibility list and add it again. Set `SIGN_IDENTITY` to a
code signing certificate when building to avoid this.

### Uninstall

Turn off **Launch at Login**, quit the app and delete it from Applications.

## Test

```sh
swift test
```

## License

[MIT](LICENSE)
