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
                if let title = group.title {
                    Section(title) {
                        ForEach(group.entries, id: \.choice) { entry in
                            Toggle(entry.label, isOn: Binding { entry.checked } set: { _ in
                                select(entry.choice)
                            })
                        }
                    }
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
}

extension ListLayout {
    var listView: ListView { self == .tiles ? .tiles : .rows }
}

extension ListView {
    var listLayout: ListLayout { self == .tiles ? .tiles : .rows }
}
#endif
