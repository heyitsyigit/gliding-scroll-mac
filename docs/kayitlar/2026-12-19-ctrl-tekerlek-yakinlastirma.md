# 2026-12-19 — Zoom with Control + wheel

Konular: zoom, modifier keys, accessibility, keyboard layout, menu bar settings, code signing

An optional setting makes Control + wheel zoom the front app, as it does on Windows.

## Amaç

On macOS, Control + wheel zooms only in a few apps. Browsers are not among them: Chrome leaves page zoom on Control + wheel out on the Mac. People coming from Windows expect it everywhere.

## Değişen

- New menu setting "Zoom with Control + Wheel", off by default. With it off, Control + wheel still passes through untouched, as before.
- With it on, each notch of a notched wheel with only Control held zooms the front app one step: wheel up zooms in, wheel down zooms out. Trackpads and the Magic Mouse are not affected.
- The app zooms by pressing the front app's own Zoom In and Zoom Out menu commands through the Accessibility API, which it already has permission for. It does not send a keyboard shortcut.
- The commands are found by their shortcuts. Zoom Out is the menu command on ⌘-. Zoom In is the command in the same menu on ⌘+ or ⌘=, in whatever form the app shows it:
  - written as + or =;
  - moved by macOS to another punctuation key, on layouts where + and = need Shift (Turkish Q shows ⌘:);
  - written with Shift and the key that types + or = on the current layout (VS Code on Turkish Q shows ⇧⌘0).
  The last two forms are only accepted within two entries of Zoom Out.
- Menus that edit the document are skipped: a menu that also holds Copy and Paste, or Bold and Underline. In those, ⌘- deletes something or shrinks the selected text.
- When no such commands are found, the wheel event is handed back to the app unchanged, so apps that zoom on Control + wheel by themselves keep working.
- Left alone on purpose: apps the user turned off with "Disable in …", and everything while the macOS screen zoom is bound to Control + wheel.
- In a browser the page no longer sees Control + wheel, so pages that use it themselves (maps, drawing tools) get page zoom instead.
- Zoom goes to the frontmost app, not to the window under the pointer.
- Only the place of the menu is remembered, until the user switches apps. The two commands are read from that menu again on every notch: some apps rebuild their menus, and the old items still accept a press but no longer zoom.
- If a slow app falls behind, extra notches are dropped instead of queued. An app that does not answer loses the notch.
- A launch argument, `--zoom-report`, lists for every running app which two commands would be pressed, without pressing anything. It only has Accessibility access when started through `open`, not from a shell.
- The copy installed on the author's Mac is now signed with a development certificate instead of ad hoc, so the Accessibility permission survives rebuilds. Builds without `SIGN_IDENTITY` lose it again.

## Doğrulama

- The app builds; the new build is installed and running with Accessibility access.
- The menu search and the press were tried on test menus built to resemble real apps, on a Turkish Q layout. All gave the expected result, and pressing ran the right command.
- The menu search, without pressing, was run against real apps on the same Mac, off the main thread as in normal use:
  - right pair found: Safari, Chrome, VS Code, Spotify, WhatsApp, Docker Desktop, Claude;
  - nothing found, as intended: Finder, Excel, Activity Monitor, System Settings, and Notes (its ⌘- sits in the Font menu, which is skipped);
  - Preview could not be read: it was listed as running but had not finished launching.
- The whole path was run in VS Code with Control + wheel notches posted by a test build: each notch was taken, the first one searched the menus, the next ones used the remembered place, and every press was accepted. Whether the window zoomed was not observable from the test.
- By hand, the user saw VS Code zoom in an earlier build and then stop, and browsers not zoom. Both had a cause that is now changed (stale menu items, and Chromium browsers being left alone).
- The user then tried the fixed build by hand and reported that it works. Which apps, and whether a fast spin was among the tries, was not said.
- Unit tests were not run. They do not run on this machine before the change either (Command Line Tools selected, Xcode licence not accepted). The new code has no unit tests.

## Vazgeçilen

- Sending ⌘+ and ⌘- as key presses, the first plan. On Turkish Q the key in the US = position types -, so a fixed key zooms the wrong way, and the key Zoom In ends up on differs between apps (⌘:, ⇧⌘0, ⌘+).
- Asking AppKit which key it moved ⌘+ to. The answer was not stable when read right after creating a menu.
- Leaving Chromium browsers alone, on the wrong belief that they zoom on Control + wheel themselves.
- Keeping the found menu items and pressing them again. VS Code rebuilds its menus, and a press on an old item reports success without doing anything.

## Açık kalan

- Apps whose zoom commands use other shortcuts are not covered. Notes has Zoom In and Zoom Out on ⇧⌘Ç and ⇧⌘Ö (⌘> and ⌘< on a US layout); TextEdit and the iWork apps probably do the same.
- Preview, Xcode, Word and PowerPoint were not checked.
