// Separate, offline checks. Compiled only with ArrowMapper, never with the app.
// All events stay in memory. Nothing is posted to the keyboard or other apps.
import AppKit
import Carbon.HIToolbox
import IOKit.hidsystem

@main struct Checks {
    @MainActor static func main() {
        var mapper = ArrowMapper()
        let right: CGEventFlags = [.maskCommand, .init(rawValue: UInt64(NX_DEVICERCMDKEYMASK))]
        let left: CGEventFlags = [.maskCommand, .init(rawValue: UInt64(NX_DEVICELCMDKEYMASK))]
        let navigation: CGEventFlags = [.maskNumericPad, .maskSecondaryFn]
        let mapping = [kVK_ANSI_H: kVK_LeftArrow, kVK_ANSI_J: kVK_DownArrow,
                       kVK_ANSI_K: kVK_UpArrow, kVK_ANSI_L: kVK_RightArrow]
        let symbols: [Int: UInt16] = [kVK_UpArrow: 0xF700, kVK_DownArrow: 0xF701,
                                     kVK_LeftArrow: 0xF702, kVK_RightArrow: 0xF703]
        var count = 0
        func check(_ code: Int, _ flags: CGEventFlags, down: Bool = true,
                   repeatKey: Bool = false, secure: Bool = false, arrow: Int? = nil,
                   keep: CGEventFlags = [], line: UInt = #line) {
            guard let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(code),
                                      keyDown: down) else { fatalError("Cannot create test event") }
            event.flags = flags
            event.setIntegerValueField(.keyboardEventAutorepeat, value: repeatKey ? 1 : 0)
            // Quartz constructs modifier events as flagsChanged instead of keyDown or keyUp.
            let originalType = event.type
            if arrow != nil { precondition(originalType == (down ? .keyDown : .keyUp), line: line) }
            mapper.remap(event, secureInput: secure)
            precondition(event.type == originalType, "event type", line: line)
            precondition(event.getIntegerValueField(.keyboardEventKeycode) == Int64(arrow ?? code),
                         "key code", line: line)
            precondition(event.flags == (arrow == nil ? flags : keep.union(navigation)),
                         "modifiers", line: line)
            precondition(event.getIntegerValueField(.keyboardEventAutorepeat) == (repeatKey ? 1 : 0),
                         "repeat", line: line)
            if let arrow, down, keep.isEmpty {
                // Verify that AppKit sees an arrow character as well as an arrow key code.
                let key = NSEvent(cgEvent: event)
                precondition(key?.characters?.utf16.first == symbols[arrow], "character", line: line)
            }
            count += 1
        }

        for code in 0..<128 {
            for flags: CGEventFlags in [[], left, .maskCommand, .maskShift, right] {
                let arrow = flags == right ? mapping[code] : nil
                check(code, flags, arrow: arrow)
                check(code, flags, down: false, arrow: arrow)
            }
        }
        for (code, arrow) in mapping {
            for extra: CGEventFlags in [[], .maskShift, .maskAlternate, .maskControl,
                                        .maskAlphaShift, [.maskShift, .maskAlternate], left] {
                check(code, right.union(extra), arrow: arrow, keep: extra)
                check(code, right.union(extra), repeatKey: true, arrow: arrow, keep: extra)
                check(code, extra, repeatKey: true, arrow: arrow, keep: extra)
                check(code, extra, down: false, arrow: arrow, keep: extra)
            }
            check(code, [], down: true)
            check(code, right, repeatKey: true) // Command pressed after the letter
            check(code, right, down: false)
            check(code, right, secure: true)
            check(code, right, down: false, secure: true)
            check(code, right, arrow: arrow)
            check(code, right, repeatKey: true, secure: true)
            check(code, [], down: false)
            check(code, right, arrow: arrow)
            check(code, []) // A fresh press after a missed release
            check(code, [], down: false)
        }

        check(kVK_ANSI_L, right, arrow: kVK_RightArrow)
        check(kVK_ANSI_K, right, arrow: kVK_UpArrow)
        check(kVK_ANSI_A, [])
        check(kVK_ANSI_L, [], down: false, arrow: kVK_RightArrow)
        check(kVK_ANSI_K, [], down: false, arrow: kVK_UpArrow)
        precondition(count == 1441)
    }
}
