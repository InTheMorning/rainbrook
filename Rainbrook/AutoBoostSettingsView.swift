#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

/// The Auto-boost screen. ADR 0047 §Where auto-boost applies gives the groups.
/// The auto-boost scope plan gives the rows of this phase. ADR 0038 rule 10 disables the live show blocks.
@MainActor
struct AutoBoostSettingsView: View {
    @State private var dailyLimit = SpendingLimitStore().limit.daily
    @State private var boostEnabled = BoostSettings().isEnabled
    @State private var boostMinimumPlaySecondsText = String(BoostSettings().minimumPlaySeconds)
    @State private var minimumPlayError: String?
    @State private var stationsAndLiveItems = BoostSettings().stationsAndLiveItems
    @State private var episodesWithoutSongs = BoostSettings().episodesWithoutSongs
    @State private var oncePerSongEachDay = BoostSettings().oncePerSongEachDay
    @State private var liveBlocks = BoostSettings().liveBlocks

    @State private var overrides = BoostOverrides().all
    @State private var selectedOverride: BoostOverrideSheet.Target?

    private var satsSentToday: Int {
        let limit = SpendingLimitStore().limit
        let today = SpendingLimit.dayKey(for: Date())
        return limit.day == today ? Int(limit.spentSats) : 0
    }

    var body: some View {
        Form {
            Section {
                Toggle("Auto-boost", isOn: $boostEnabled)
                    .accessibilityIdentifier("autoBoostToggle")
                // ADR 0047 §Where auto-boost applies names the row. The prompt alone hid the name after an entry.
                LabeledContent("Minimum play time") {
                    HStack {
                        TextField("Minimum play time", text: $boostMinimumPlaySecondsText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .accessibilityIdentifier("boostMinimumPlaySecondsField")
                        Text(unitWord(appText("%lld|seconds", count: Int(boostMinimumPlaySecondsText) ?? 0)))
                            .foregroundStyle(.textMuted)
                    }
                }
                if let minimumPlayError {
                    Text(minimumPlayError).foregroundStyle(Color.danger)
                }
                Toggle("Once per song each day", isOn: $oncePerSongEachDay)
                    .accessibilityIdentifier("oncePerSongEachDayToggle")
            } header: {
                Text("Auto-boost").foregroundStyle(.textMuted)
            } footer: {
                Text(appText("Auto-boost pays your boost amount of %@, unless an override applies.",
                             boostCountText(count: Int64(BoostSettings().amountSats), unit: .sat, language: appLanguage)))
                    .foregroundStyle(.textMuted)
            }

            Section {
                DailyLimitPicker(dailyLimit: $dailyLimit, pickerIdentifier: "autoBoostDailyLimitPicker")
                LabeledContent(appText("Sats sent today"), mutedValue: boostCountText(count: Int64(satsSentToday), unit: .sat, language: appLanguage))
            } header: {
                Text("Limit").foregroundStyle(.textMuted)
            } footer: {
                Text("The daily limit stops auto-boost, not a manual boost.").foregroundStyle(.textMuted)
            }

            Section {
                Toggle("Stations and live items", isOn: $stationsAndLiveItems)
                    .accessibilityIdentifier("stationsAndLiveItemsToggle")
                Toggle("Episodes without songs", isOn: $episodesWithoutSongs)
                    .accessibilityIdentifier("episodesWithoutSongsToggle")
                Text("Live show blocks")
                    .foregroundStyle(.textMuted)
                Toggle("Songs", isOn: $liveBlocks.music)
                    .disabled(!stationsAndLiveItems)
                    .accessibilityIdentifier("liveBlocksMusicToggle")
                Toggle("Chapters", isOn: $liveBlocks.chapter)
                    .disabled(!stationsAndLiveItems)
                    .accessibilityIdentifier("liveBlocksChapterToggle")
                Toggle(appText("Show", context: "podcast"), isOn: $liveBlocks.podcast)
                    .disabled(!stationsAndLiveItems)
                    .accessibilityIdentifier("liveBlocksPodcastToggle")
                Toggle("Other blocks", isOn: $liveBlocks.other)
                    .disabled(!stationsAndLiveItems)
                    .accessibilityIdentifier("liveBlocksOtherToggle")
            } header: {
                Text("Where it applies").foregroundStyle(.textMuted)
            } footer: {
                if !stationsAndLiveItems {
                    Text("Turn on Stations and live items to use these.").foregroundStyle(.textMuted)
                }
            }

            if !overrides.isEmpty {
                Section(mutedTitle: appText("Overrides")) {
                    ForEach(overrides, id: \.target) { override in
                        Button {
                            selectedOverride = .init(target: override.target, name: override.name)
                        } label: {
                            HStack {
                                Text(override.name).foregroundStyle(.primary)
                                Spacer()
                                switch override.choice {
                                case .never: Text("Off").foregroundStyle(.textMuted)
                                case .amount(let sats): Text(boostCountText(count: Int64(sats), unit: .sat, language: appLanguage)).foregroundStyle(.textMuted)
                                }
                            }
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                    }
                }
            }
        }
        .keyboardDismissal(.screen)
        .onChange(of: boostEnabled) { _, value in BoostSettings().isEnabled = value }
        .onChange(of: stationsAndLiveItems) { _, value in BoostSettings().stationsAndLiveItems = value }
        .onChange(of: episodesWithoutSongs) { _, value in BoostSettings().episodesWithoutSongs = value }
        .onChange(of: oncePerSongEachDay) { _, value in BoostSettings().oncePerSongEachDay = value }
        .onChange(of: liveBlocks) { _, value in BoostSettings().liveBlocks = value }
        .onChange(of: boostMinimumPlaySecondsText) { _, text in
            switch boostEditMinimumPlaySeconds(text: text, stored: Int64(BoostSettings().minimumPlaySeconds), language: appLanguage) {
            case .valid(let value):
                BoostSettings().minimumPlaySeconds = Int(value)
                minimumPlayError = nil
            case .invalid(let error): minimumPlayError = error
            }
        }
        .sheet(item: $selectedOverride, onDismiss: { overrides = BoostOverrides().all }) { target in
            BoostOverrideSheet(targets: [target])
        }
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)) { _ in
            overrides = BoostOverrides().all
        }
        .navigationTitle("Auto-boost")
        .navigationBarTitleDisplayMode(.inline)
    }
}
#endif
