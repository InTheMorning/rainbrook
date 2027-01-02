#if os(iOS)
import MusicIndexFFI
import RainbrookCore
import SwiftUI

/// The one list menu control of each list (musicindex ADR 0181). musicindex-lib gives the menu.
struct CrateListMenu: View {
    let menu: ListMenu
    let select: (ListMenuChoice) -> Void

    init(menu: ListMenu, select: @escaping (ListMenuChoice) -> Void) {
        self.menu = menu
        self.select = select
    }

    init(menu: ListMenu, list: PhoneList) {
        self.init(menu: menu) { choice in
            let preferences = PhoneListPreferences.shared
            switch choice {
            case .sort(let sort): preferences.selectSort(sort, for: list)
            case .view(let layout): preferences.selectLayout(layout, for: list)
            default: break
            }
        }
    }

    var body: some View {
        Menu {
            ForEach(menu.groups, id: \.entries.first?.choice) { group in
                if let title = group.title, group.hasSorts, menu.groups.count > 1 {
                    // The sorts are in a submenu, because iOS limits the height of an open menu (ADR 0046 item 11).
                    // A menu with no other group shows them with no submenu (ADR 0042 item 10).
                    // iOS shows the second text as the subtitle of the row.
                    Menu {
                        checkedEntries(group)
                    } label: {
                        Text(title)
                        if let current = group.entries.first(where: \.checked) { Text(current.label) }
                    }
                } else if let title = group.title {
                    Section(title) { checkedEntries(group) }
                } else {
                    Section {
                        ForEach(group.entries, id: \.choice) { entry in
                            Button(entry.label) { select(entry.choice) }
                        }
                    }
                }
            }
        } label: {
            Image(systemName: "line.3.horizontal.decrease")
                .overlay(alignment: .topTrailing) {
                    if menu.filterActive {
                        Circle()
                            .fill(Color(token: ColorTokens.accent))
                            .frame(width: 8, height: 8)
                            // The dot is outside the corner of the symbol and does not cover it.
                            .offset(x: 8, y: -8)
                            .accessibilityHidden(true)
                    }
                }
                .padding(8)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .menuOrder(.fixed)
        .accessibilityLabel(menu.accessibleName)
    }

    private func checkedEntries(_ group: ListMenuGroup) -> some View {
        ForEach(group.entries, id: \.choice) { entry in
            Toggle(entry.label, isOn: Binding { entry.checked } set: { _ in select(entry.choice) })
        }
    }
}

private extension ListMenuGroup {
    var hasSorts: Bool {
        if case .sort = entries.first?.choice { true } else { false }
    }
}

extension ListLayout {
    var listView: ListView { self == .tiles ? .tiles : .rows }
}

extension ListView {
    var listLayout: ListLayout { self == .tiles ? .tiles : .rows }
}
#endif
