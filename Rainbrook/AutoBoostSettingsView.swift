#if os(iOS)
import SwiftUI
#if SWIFT_PACKAGE
import RainbrookCore
#endif

/// The Auto-boost screen. ADR 0036 §Where auto-boost applies gives the groups.
/// The auto-boost scope plan gives the rows of this phase. ADR 0038 rule 10 disables the live show blocks.
@MainActor
struct AutoBoostSettingsView: View {
    @Binding var dailyLimitSats: Int
    @Binding var boostEnabled: Bool
    @Binding var boostAmountText: String
    @Binding var boostMinimumPlaySecondsText: String
    @Binding var stationsAndLiveItems: Bool
    @Binding var oncePerSongEachDay: Bool
    @Binding var liveBlocks: LiveBlockSelection

    private var satsSentToday: Int {
        let limit = SpendingLimitStore().limit
        let today = SpendingLimit.dayKey(for: Date())
        return limit.day == today ? limit.spentSats : 0
    }

    var body: some View {
        Form {
            Section {
                Toggle("Auto-boost", isOn: $boostEnabled)
                    .accessibilityIdentifier("autoBoostToggle")
                HStack {
                    TextField("Boost amount", text: $boostAmountText)
                        .keyboardType(.numberPad)
                        .accessibilityIdentifier("autoBoostAmountField")
                    Text("sats")
                        .foregroundStyle(.secondary)
                }
                if BoostSettings.parseAmount(boostAmountText) == nil {
                    Text("Enter 1 to 100,000 sats.")
                        .foregroundStyle(.red)
                }
                HStack {
                    TextField("Minimum play time", text: $boostMinimumPlaySecondsText)
                        .keyboardType(.numberPad)
                        .accessibilityIdentifier("boostMinimumPlaySecondsField")
                    Text("seconds")
                        .foregroundStyle(.secondary)
                }
                if BoostSettings.parseMinimumPlaySeconds(boostMinimumPlaySecondsText) == nil {
                    Text("Enter 0 to 600 seconds.")
                        .foregroundStyle(.red)
                }
                Toggle("Once per song each day", isOn: $oncePerSongEachDay)
                    .accessibilityIdentifier("oncePerSongEachDayToggle")
            } header: {
                Text("Auto-boost")
            }

            Section {
                Toggle("Stations and live items", isOn: $stationsAndLiveItems)
                    .accessibilityIdentifier("stationsAndLiveItemsToggle")
                Text("Live show blocks")
                    .foregroundStyle(.secondary)
                Toggle("Songs", isOn: $liveBlocks.music)
                    .disabled(!stationsAndLiveItems)
                    .accessibilityIdentifier("liveBlocksMusicToggle")
                Toggle("Chapters", isOn: $liveBlocks.chapter)
                    .disabled(!stationsAndLiveItems)
                    .accessibilityIdentifier("liveBlocksChapterToggle")
                Toggle("Show", isOn: $liveBlocks.podcast)
                    .disabled(!stationsAndLiveItems)
                    .accessibilityIdentifier("liveBlocksPodcastToggle")
                Toggle("Other blocks", isOn: $liveBlocks.other)
                    .disabled(!stationsAndLiveItems)
                    .accessibilityIdentifier("liveBlocksOtherToggle")
            } header: {
                Text("Where it applies")
            } footer: {
                if !stationsAndLiveItems {
                    Text("Turn on Stations and live items to use these.")
                }
            }

            Section {
                Picker("Daily limit", selection: $dailyLimitSats) {
                    ForEach(SpendingLimit.choices, id: \.self) { sats in
                        Text("\(sats) sats").tag(sats)
                    }
                }
                .accessibilityIdentifier("autoBoostDailyLimitPicker")
                LabeledContent("Sats sent today", value: "\(satsSentToday) sats")
            } header: {
                Text("Limit")
            }
        }
        .navigationTitle("Auto-boost")
        .navigationBarTitleDisplayMode(.inline)
    }
}
#endif
