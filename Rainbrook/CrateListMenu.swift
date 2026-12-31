#if os(iOS)
import MusicIndexFFI
import RainbrookCore
import SwiftUI

struct CrateListMenu: View {
    let menu: MusicIndexFFI.ListMenu
    let list: PhoneList
    private let preferences = PhoneListPreferences.shared

    var body: some View {
        Menu {
            if !menu.sorts.isEmpty {
                Section(menu.sortTitle) {
                    ForEach(menu.sorts, id: \.sort) { entry in
                        // A toggle draws the check mark and gives its state to VoiceOver.
                        Toggle(entry.label, isOn: Binding { entry.checked } set: { _ in
                            preferences.selectSort(entry.sort, for: list)
                        })
                    }
                }
            }
            if !menu.layouts.isEmpty {
                Section(menu.viewTitle) {
                    ForEach(menu.layouts, id: \.layout) { entry in
                        Toggle(entry.label, isOn: Binding { entry.checked } set: { _ in
                            preferences.selectLayout(entry.layout, for: list)
                        })
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(menu.sortName).fixedSize(horizontal: false, vertical: true)
                Image(systemName: RainbrookCore.ListMenu.Entry.view(menu.layout.listView).symbol ?? "list.bullet")
            }
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .menuOrder(.fixed)
        .accessibilityLabel(menu.accessibleName)
    }
}

extension ListLayout {
    var listView: ListView { self == .tiles ? .tiles : .rows }
}
#endif
