# Vimbiner

**macOS 14+** · **Swift 6** · **Quartz Event Services** · **MIT**

Move the cursor with Vim-style keys in macOS apps. Hold **Right Command** and use **H J K L** without leaving the home row. Left Command shortcuts keep working.

![Right Command with H moves left, J moves down, K moves up and L moves right.](docs/keys.svg)

Add **Shift** to select text, or **Option** with H or L to move by word in standard Mac text fields. Hold a key to repeat. Vimbiner uses the physical US keyboard positions, so the printed letters can differ on other layouts.

## Build and run

You need macOS 14 or later and Apple's Swift 6 toolchain. If you need the Command Line Tools, run `xcode-select --install` first. The build uses only Apple frameworks and targets your Mac's architecture.

```sh
git clone https://github.com/Shreshth114/Vimbiner.git
cd Vimbiner
./test.sh
./build.sh
open build
```

1. In Finder, drag **Vimbiner.app** to **Applications**. Open it and look for the keyboard icon in the menu bar.
2. Open **System Settings → Privacy & Security → Accessibility**. Click **+**, choose the installed copy of **Vimbiner.app**, and turn it on. Only Vimbiner needs access.
3. Choose **Enable** from the keyboard menu. When the menu says **Vimbiner — On**, try it in TextEdit. Type `cat`, press **Right ⌘ + H** to move between the **a** and **t**, then **Right ⌘ + L** to return to the end.

**Disable** disconnects the keyboard filter and clears its state. **Quit Vimbiner** exits the app. If already authorized, it enables the filter when you open it again. Vimbiner installs no login item or background helper.

## How the remapper works

Vimbiner registers an active `CGEventTap` at the head of the login session's event stream. A `CFMachPort` delivers key-down and key-up events on the main run loop. The callback mutates the incoming event in place, so it never needs to post a second event or suppress its own output.

### Distinguishing left and right Command

The generic `maskCommand` flag cannot tell the two keys apart. [ArrowMapper](Vimbiner.swift#L6-L51) checks it alongside the device-specific `NX_DEVICERCMDKEYMASK` bit. For a match, the mapper removes Right Command and retains the generic Command flag only if `NX_DEVICELCMDKEYMASK` is also set. It preserves the other modifiers and adds the numeric-pad and function flags that AppKit expects on arrow keys.

### Matching a release to its original press

Try pressing **Right ⌘ + L**, lifting **⌘** first, then releasing **L**. A mapper that checks the current modifiers on every event would send a Right Arrow press followed by an L release. Vimbiner keeps a set of at most four physical key codes to pair the events correctly.

| Input | Change to the held set | Event delivered to the app |
| --- | --- | --- |
| Fresh H, J, K or L press with Right ⌘ | Insert the key | Corresponding arrow down |
| Fresh press of that key without Right ⌘ | Clear any stale entry | Original key down |
| Autorepeat | No change | Repeat the arrow only if the key is in the set |
| Key release | Remove the key | Arrow up only if the key was in the set |
| Secure Input reported | Clear the set | Pass any delivered event through unchanged |

If macOS disables the tap, Vimbiner invalidates its port, resets the mapper and waits for you to re-enable it. There is no polling loop.

## What can Vimbiner see?

Accessibility is a broad permission. The [macOS keyboard filter](https://developer.apple.com/documentation/coregraphics/cgevent) receives key presses and releases across apps. You can inspect the entire implementation in [Vimbiner.swift](Vimbiner.swift).

- During ordinary typing, with Right Command up and no remapped keys held, the filter returns before reading the key code.
- It tracks only which of the four mapped keys are currently held, so key repeats and releases work even if you lift Command first. It never converts input into typed text or saves a keystroke history.
- When macOS reports Secure Input, Vimbiner skips remapping and clears the held keys. Some password fields may not enable Secure Input.
- The app has no networking, logging, analytics, clipboard access, update service or third-party dependencies.

## Tests and troubleshooting

[The tests](Checks.swift) check 1,441 synthetic events in memory, including simultaneous presses, modifier combinations, Secure Input and key release order. [The test script](test.sh) compiles the same mapper with the menu and system filter excluded. Tests require no Accessibility access and send no keystrokes to apps.

- **Access looks enabled but shortcuts do nothing.** Quit Vimbiner, remove its entry with **−** in Accessibility, then add the installed copy again and reopen it. A [locally signed build](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements) can need fresh approval after an update.
- **Movement is unexpected.** Quit any other remapper handling the same shortcuts. Some games, remote desktops and raw-input apps may handle keys differently.
- **The menu says Paused by macOS.** Select **Enable** to retry.
- **Rebuilding.** Move the previous app out of `build/` first. [The build script](build.sh) refuses to overwrite an existing app.

To uninstall, quit Vimbiner, remove its Accessibility entry, and move the app to the Trash.

## License

[MIT](LICENSE)
