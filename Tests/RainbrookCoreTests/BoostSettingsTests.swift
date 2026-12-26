import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// ADR 0047 §Settings.
final class BoostSettingsTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        suiteName = "BoostSettingsTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testDefaultsAreOffAndOneHundredSats() {
        let settings = BoostSettings(defaults: defaults)

        XCTAssertFalse(settings.isEnabled)
        XCTAssertEqual(settings.amountSats, 100)
    }

    func testStoredValuesAreSaved() {
        let settings = BoostSettings(defaults: defaults)
        settings.isEnabled = true
        settings.amountSats = 500

        let read = BoostSettings(defaults: defaults)
        XCTAssertTrue(read.isEnabled)
        XCTAssertEqual(read.amountSats, 500)
    }

    func testLiveBlockDefaultsAndStoredValues() {
        let settings = BoostSettings(defaults: defaults)
        XCTAssertEqual(settings.liveBlocks, RelayBlockSelection())
        XCTAssertEqual(settings.liveBlocks, RelayBlockSelection(music: true, chapter: false, podcast: false, other: false))

        settings.liveBlocks = RelayBlockSelection(music: false, chapter: true, podcast: true, other: true)
        XCTAssertEqual(
            BoostSettings(defaults: defaults).liveBlocks,
            RelayBlockSelection(music: false, chapter: true, podcast: true, other: true)
        )
    }

    func testAutoBoostScopeDefaultsAndStoredValues() {
        let settings = BoostSettings(defaults: defaults)
        XCTAssertTrue(settings.stationsAndLiveItems)
        XCTAssertTrue(settings.oncePerSongEachDay)
        XCTAssertFalse(settings.episodesWithoutSongs)
        settings.stationsAndLiveItems = false
        settings.oncePerSongEachDay = false
        settings.episodesWithoutSongs = true
        let read = BoostSettings(defaults: defaults)
        XCTAssertFalse(read.stationsAndLiveItems)
        XCTAssertFalse(read.oncePerSongEachDay)
        XCTAssertTrue(read.episodesWithoutSongs)
    }

    func testStoredAmountOfZeroGivesOneHundredSats() {
        defaults.set(0, forKey: "rainbrook.autoBoost.amountSats")

        let settings = BoostSettings(defaults: defaults)
        XCTAssertEqual(settings.amountSats, BoostSettings.defaultAmountSats)
    }

    func testStoredAmountOverTheMaximumGivesOneHundredSats() {
        defaults.set(100_001, forKey: "rainbrook.autoBoost.amountSats")

        let settings = BoostSettings(defaults: defaults)
        XCTAssertEqual(settings.amountSats, BoostSettings.defaultAmountSats)
    }

    func testStoredAmountOfOneStays() {
        defaults.set(1, forKey: "rainbrook.autoBoost.amountSats")

        let settings = BoostSettings(defaults: defaults)
        XCTAssertEqual(settings.amountSats, 1)
    }

    func testStoredAmountOfOneHundredThousandStays() {
        defaults.set(100_000, forKey: "rainbrook.autoBoost.amountSats")

        let settings = BoostSettings(defaults: defaults)
        XCTAssertEqual(settings.amountSats, 100_000)
    }

    func testMessageDefaultIsEmpty() {
        let settings = BoostSettings(defaults: defaults)
        XCTAssertEqual(settings.message, "")
    }

    func testMessageSetterCutsTwoHundredFiftyCharactersToTwoHundred() {
        let settings = BoostSettings(defaults: defaults)
        settings.message = String(repeating: "a", count: 250)
        XCTAssertEqual(settings.message.count, BoostSettings.maxMessageLength)
    }

    func testSenderNameDefaultIsEmpty() {
        let settings = BoostSettings(defaults: defaults)
        XCTAssertEqual(settings.senderName, "")
    }

    func testSenderNameSetterCutsSeventyCharactersToSixtyFour() {
        let settings = BoostSettings(defaults: defaults)
        settings.senderName = String(repeating: "a", count: 70)
        XCTAssertEqual(settings.senderName.count, BoostSettings.maxNameLength)
    }

    /// musicindex ADR 0145 R-ABOUT-5 items 1 and 6: the name has the first section, and the group **Each boost**
    /// has no name field.
    func testTheNameSectionIsFirstAndEachBoostHasTwoFields() {
        XCTAssertEqual(BoostsScreenSection.allCases, [.senderName, .autoBoost, .eachBoost, .lastBoost, .history])
        XCTAssertEqual(EachBoostField.allCases.map(\.title), ["Boost amount", "Boost message"])
    }

    /// musicindex ADR 0145 R-ABOUT-5: the words P4, P5, P7 and P8.
    func testBoostTextNoticeWords() {
        XCTAssertEqual(BoostTextNotice.eachBoostFooter,
                       "The artists and podcasters that receive a boost also receive the boost message and your name.")
        XCTAssertEqual(BoostTextNotice.sendFooter,
                       "The artists and podcasters that receive this boost also receive the message and your name.")
        XCTAssertEqual(BoostTextNotice.senderNameFooter,
                       "Each boost sends this name, automatic or manual. You can change it for one boost before you send it.")
        XCTAssertEqual(BoostTextNotice.noSenderNamePrompt, "No name: add one for this boost")
    }

    /// musicindex ADR 0145 R-ABOUT-5 items 4 and 5: a stored app name of an earlier version does not go into a
    /// boost, and the start call deletes it.
    func testStoredAppNameIsIgnoredAndRemoved() {
        defaults.set("MyApp", forKey: BoostSettings.removedAppNameKey)
        let settings = BoostSettings(defaults: defaults)
        XCTAssertEqual(settings.sender(appVersion: nil).appName, "Rainbrook")
        XCTAssertEqual(BoostSettings.sender(message: "Hi", senderName: "", appVersion: nil).appName, "Rainbrook")
        settings.removeStoredAppName()
        XCTAssertNil(defaults.object(forKey: BoostSettings.removedAppNameKey))
    }

    // MARK: - Minimum play time (ADR 0047 §The minimum play time)

    func testMinimumPlaySecondsDefaultIsSixty() {
        let settings = BoostSettings(defaults: defaults)
        XCTAssertEqual(settings.minimumPlaySeconds, 60)
    }

    func testMinimumPlaySecondsStoredValueIsSaved() {
        let settings = BoostSettings(defaults: defaults)
        settings.minimumPlaySeconds = 30

        let read = BoostSettings(defaults: defaults)
        XCTAssertEqual(read.minimumPlaySeconds, 30)
    }

    func testStoredMinimumPlaySecondsOverTheMaximumGivesSixty() {
        defaults.set(601, forKey: "rainbrook.autoBoost.minimumPlaySeconds")

        let settings = BoostSettings(defaults: defaults)
        XCTAssertEqual(settings.minimumPlaySeconds, BoostSettings.defaultMinimumPlaySeconds)
    }
}
