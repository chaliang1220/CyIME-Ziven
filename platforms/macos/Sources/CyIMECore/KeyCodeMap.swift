import Foundation

/// Translates macOS virtual key codes & modifier flags into X11 KeySym / Rime modifier masks.
public enum RimeKeyCodeMap {
    // Rime / X11 modifier masks
    public static let kShiftMask: Int32 = 1 << 0
    public static let kLockMask: Int32 = 1 << 1
    public static let kControlMask: Int32 = 1 << 2
    public static let kMod1Mask: Int32 = 1 << 3    // Alt / Option
    public static let kSuperMask: Int32 = 1 << 26  // Command
    public static let kReleaseMask: Int32 = 1 << 30

    // Common X11 KeySyms expected by librime
    public static let XK_BackSpace: Int32 = 0xff08
    public static let XK_Tab: Int32 = 0xff09
    public static let XK_Return: Int32 = 0xff0d
    public static let XK_Escape: Int32 = 0xff1b
    public static let XK_Delete: Int32 = 0xffff
    public static let XK_Home: Int32 = 0xff50
    public static let XK_Left: Int32 = 0xff51
    public static let XK_Up: Int32 = 0xff52
    public static let XK_Right: Int32 = 0xff53
    public static let XK_Down: Int32 = 0xff54
    public static let XK_Page_Up: Int32 = 0xff55
    public static let XK_Page_Down: Int32 = 0xff56
    public static let XK_End: Int32 = 0xff57
    public static let XK_F4: Int32 = 0xffc1
    public static let XK_Shift_L: Int32 = 0xffe1
    public static let XK_Shift_R: Int32 = 0xffe2
    public static let XK_Caps_Lock: Int32 = 0xffe5
    public static let XK_space: Int32 = 0x0020

    // macOS Carbon virtual key codes (HIToolbox/Events.h)
    private static let specialMacKeyCodes: [UInt16: Int32] = [
        0x24: XK_Return,     // kVK_Return
        0x4C: XK_Return,     // kVK_ANSI_KeypadEnter
        0x30: XK_Tab,        // kVK_Tab
        0x31: XK_space,      // kVK_Space
        0x33: XK_BackSpace,  // kVK_Delete (Backspace)
        0x75: XK_Delete,     // kVK_ForwardDelete
        0x35: XK_Escape,     // kVK_Escape
        0x7B: XK_Left,       // kVK_LeftArrow
        0x7C: XK_Right,      // kVK_RightArrow
        0x7D: XK_Down,       // kVK_DownArrow
        0x7E: XK_Up,         // kVK_UpArrow
        0x73: XK_Home,       // kVK_Home
        0x77: XK_End,        // kVK_End
        0x74: XK_Page_Up,    // kVK_PageUp
        0x79: XK_Page_Down,  // kVK_PageDown
        0x76: XK_F4,         // kVK_F4
    ]

    public static func rimeKeyCode(macKeyCode: UInt16, characters: String?, charactersIgnoringModifiers: String?) -> Int32? {
        if let special = specialMacKeyCodes[macKeyCode] {
            return special
        }
        // Prefer printable ASCII character from `characters` (respects Shift punctuation like ? ! :)
        if let chars = characters, let scalar = chars.unicodeScalars.first {
            let value = scalar.value
            if value >= 0x20 && value <= 0x7E {
                return Int32(value)
            }
        }
        if let chars = charactersIgnoringModifiers, let scalar = chars.unicodeScalars.first {
            let value = scalar.value
            if value >= 0x20 && value <= 0x7E {
                return Int32(value)
            }
        }
        return nil
    }

    public static func rimeModifierMask(
        shift: Bool,
        capsLock: Bool,
        control: Bool,
        option: Bool,
        command: Bool,
        isRelease: Bool = false
    ) -> Int32 {
        var mask: Int32 = 0
        if shift { mask |= kShiftMask }
        if capsLock { mask |= kLockMask }
        if control { mask |= kControlMask }
        if option { mask |= kMod1Mask }
        if command { mask |= kSuperMask }
        if isRelease { mask |= kReleaseMask }
        return mask
    }
}
