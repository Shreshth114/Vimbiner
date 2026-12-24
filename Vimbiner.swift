import AppKit
import ApplicationServices
import Carbon.HIToolbox
import IOKit.hidsystem

struct ArrowMapper {
    // Only the four currently remapped keys can be in this set. No event history.
    private var held: Set<Int> = []
    private static let right = CGEventFlags(rawValue: UInt64(NX_DEVICERCMDKEYMASK))
    private static let left = CGEventFlags(rawValue: UInt64(NX_DEVICELCMDKEYMASK))

    mutating func remap(_ event: CGEvent, secureInput: Bool) {
        if secureInput {
            held.removeAll()
            return
        }
        guard event.type == .keyDown || event.type == .keyUp else { return }
        var flags = event.flags
        let rightDown = flags.contains([.maskCommand, Self.right])
        guard rightDown || !held.isEmpty else { return }

        let code = Int(event.getIntegerValueField(.keyboardEventKeycode))
        let arrow: Int
        switch code {
        case kVK_ANSI_H: arrow = kVK_LeftArrow
        case kVK_ANSI_J: arrow = kVK_DownArrow
        case kVK_ANSI_K: arrow = kVK_UpArrow
        case kVK_ANSI_L: arrow = kVK_RightArrow
        default: return
        }

        // Match repeats and releases to the original press, even if Command lifts first.
        if event.type == .keyUp {
            guard held.remove(code) != nil else { return }
        } else if event.getIntegerValueField(.keyboardEventAutorepeat) != 0 {
            guard held.contains(code) else { return }
        } else if rightDown {
            held.insert(code)
        } else {
            held.remove(code) // A fresh plain press supersedes a missed release.
            return
        }

        // Consume only Right Command. Keep Shift, Option, Control and Left Command.
        flags.remove(Self.right)
        if !flags.contains(Self.left) { flags.remove(.maskCommand) }
        flags.formUnion([.maskNumericPad, .maskSecondaryFn]) // macOS arrow flags
        event.setIntegerValueField(.keyboardEventKeycode, value: Int64(arrow))
        event.flags = flags
    }
}

#if !MAPPER_TESTS
@main @MainActor
final class Vimbiner: NSObject, NSApplicationDelegate {
    private static let instance = Vimbiner()
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let status = NSMenuItem()
    private let toggle = NSMenuItem()
    private var tap: CFMachPort?
    private var mapper = ArrowMapper()

    static func main() {
        let app = NSApplication.shared
        app.delegate = instance
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        menu.addItem(status)
        menu.addItem(withTitle: "Right ⌘    H ←    J ↓    K ↑    L →", action: nil, keyEquivalent: "")
        menu.addItem(.separator())
        toggle.target = self
        toggle.action = #selector(toggleMapping)
        menu.addItem(toggle)
        menu.addItem(withTitle: "Quit Vimbiner", action: #selector(NSApplication.terminate(_:)),
                     keyEquivalent: "q").target = NSApp
        item.menu = menu
        if AXIsProcessTrusted() { enable() } else { show("Accessibility access needed") }
    }

    private func show(_ message: String) {
        let on = tap != nil
        status.title = "Vimbiner — " + message
        toggle.title = on ? "Disable" : "Enable"
        item.button?.toolTip = status.title
        item.button?.image = NSImage(systemSymbolName: on ? "keyboard.fill" : "keyboard",
                                     accessibilityDescription: status.title)
    }

    @objc private func toggleMapping() {
        if tap != nil {
            stop("Off")
            return
        }
        guard AXIsProcessTrusted() else {
            let alert = NSAlert()
            alert.messageText = "Vimbiner is off"
            alert.informativeText = "Open System Settings → Privacy & Security → Accessibility. "
                + "Add and allow Vimbiner.app, then choose Enable again."
            NSApp.activate()
            alert.runModal()
            return
        }
        enable()
    }

    private func enable() {
        let mask = (CGEventMask(1) << CGEventType.keyDown.rawValue)
                 | (CGEventMask(1) << CGEventType.keyUp.rawValue)
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: mask, callback: { _, type, event, _ in
                // The tap is attached only to the main run loop.
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    MainActor.assumeIsolated { Vimbiner.instance.stop("Paused by macOS") }
                    return nil
                }
                MainActor.assumeIsolated {
                    Vimbiner.instance.mapper.remap(event, secureInput: IsSecureEventInputEnabled())
                }
                return .passUnretained(event)
            }, userInfo: nil
        ) else {
            show("Off — check Accessibility and retry")
            return
        }

        guard let source = CFMachPortCreateRunLoopSource(nil, port, 0) else {
            CFMachPortInvalidate(port)
            show("Off — could not attach keyboard filter")
            return
        }
        tap = port
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        guard CGEvent.tapIsEnabled(tap: port) else {
            stop("Off — check Accessibility and retry")
            return
        }
        show("On")
    }

    private func stop(_ message: String) {
        if let tap { CFMachPortInvalidate(tap) }
        tap = nil
        mapper = ArrowMapper()
        show(message)
    }
}
#endif
