#if os(iOS)
import SwiftUI

extension View {
    /// Breaks an address at a character, with no hyphen. A system hyphen at a line break looks like a part of the
    /// address. "zxx" is the BCP 47 code for "no linguistic content", and the system has no hyphenation for it.
    func breaksWithNoHyphen() -> some View {
        typesettingLanguage(Locale.Language(identifier: "zxx"))
    }
}
#endif
