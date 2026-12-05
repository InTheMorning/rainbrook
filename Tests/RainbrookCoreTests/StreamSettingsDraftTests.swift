import XCTest
@testable import RainbrookCore

final class StreamSettingsDraftTests: XCTestCase {
    private func makeDraft(
        chimeEnabled: Bool, dailyLimit: DailyLimit = .sats(1000), streamQuality: StreamQuality = .medium,
        boostEnabled: Bool, boostAmountText: String = "100", boostMessage: String = "",
        boostSenderName: String = "", boostAppName: String = "", boostMinimumPlaySecondsText: String = "60"
    ) -> StreamSettingsDraft {
        StreamSettingsDraft(
            chimeEnabled: chimeEnabled, dailyLimit: dailyLimit, streamQuality: streamQuality,
            boostEnabled: boostEnabled, boostAmountText: boostAmountText,
            boostMessage: boostMessage, boostSenderName: boostSenderName, boostAppName: boostAppName,
            boostMinimumPlaySecondsText: boostMinimumPlaySecondsText
        )
    }

    func testUnchangedDraftCannotSave() {
        XCTAssertFalse(makeDraft(chimeEnabled: true, boostEnabled: false).canSave)
    }

    func testChangeBackToSavedValueCannotSave() {
        var draft = makeDraft(chimeEnabled: true, boostEnabled: false)
        draft.chimeEnabled = false
        draft.chimeEnabled = true
        XCTAssertFalse(draft.canSave)
    }

    func testChimeChangeAloneCanSave() {
        var draft = makeDraft(chimeEnabled: true, boostEnabled: false)
        draft.chimeEnabled = false
        XCTAssertTrue(draft.canSave)
    }

    func testThenPlayStationChangeAloneCanSaveAndRevert() {
        var draft = makeDraft(chimeEnabled: true, boostEnabled: false)
        XCTAssertFalse(draft.thenPlayStation)
        XCTAssertFalse(draft.savedThenPlayStation)
        draft.thenPlayStation = true
        XCTAssertTrue(draft.canSave)
        draft.thenPlayStation = false
        XCTAssertFalse(draft.canSave)
    }

    func testSavedThenPlayStationDoesNotEnableSave() {
        let draft = StreamSettingsDraft(
            chimeEnabled: true, dailyLimit: .sats(1000), streamQuality: .medium,
            boostEnabled: false, boostAmountText: "100", boostMessage: "",
            boostSenderName: "", boostAppName: "", boostMinimumPlaySecondsText: "60",
            thenPlayStation: true
        )
        XCTAssertTrue(draft.thenPlayStation)
        XCTAssertTrue(draft.savedThenPlayStation)
        XCTAssertFalse(draft.canSave)
    }

    func testDailyLimitChangeAloneCanSave() {
        var draft = makeDraft(chimeEnabled: true, boostEnabled: false)
        draft.dailyLimit = .sats(2500)
        XCTAssertTrue(draft.canSave)
    }

    func testDailyLimitKindChangeAloneCanSave() {
        var draft = makeDraft(chimeEnabled: true, boostEnabled: false)
        draft.dailyLimit = .noLimit
        XCTAssertTrue(draft.canSave)
    }

    func testStreamQualityChangeAloneCanSave() {
        var draft = makeDraft(chimeEnabled: true, boostEnabled: false)
        draft.streamQuality = .low
        XCTAssertTrue(draft.canSave)
    }

    func testStreamQualityChangeBackToSavedValueCannotSave() {
        var draft = makeDraft(chimeEnabled: true, boostEnabled: false)
        draft.streamQuality = .low
        draft.streamQuality = .medium
        XCTAssertFalse(draft.canSave)
    }

    func testHLSBufferChangeAloneCanSave() {
        var draft = makeDraft(chimeEnabled: true, boostEnabled: false)
        draft.hlsBuffer = .seconds60
        XCTAssertTrue(draft.canSave)
        draft.hlsBuffer = .seconds30
        XCTAssertFalse(draft.canSave)
    }

    func testBoostEnabledChangeAloneCanSave() {
        var draft = makeDraft(chimeEnabled: true, boostEnabled: false)
        draft.boostEnabled = true
        XCTAssertTrue(draft.canSave)
    }

    func testLiveBlockChangeAloneCanSave() {
        var draft = makeDraft(chimeEnabled: true, boostEnabled: false)
        draft.liveBlocks.music = false
        XCTAssertTrue(draft.canSave)
    }

    func testEachAutoBoostScopeChangeAloneCanSave() {
        var stations = makeDraft(chimeEnabled: true, boostEnabled: false)
        stations.stationsAndLiveItems = false
        XCTAssertTrue(stations.canSave)
        var daily = makeDraft(chimeEnabled: true, boostEnabled: false)
        daily.oncePerSongEachDay = false
        XCTAssertTrue(daily.canSave)
        var episodes = makeDraft(chimeEnabled: true, boostEnabled: false)
        episodes.episodesWithoutSongs = true
        XCTAssertTrue(episodes.canSave)
    }

    func testBoostAmountChangeAloneCanSave() {
        var draft = makeDraft(chimeEnabled: true, boostEnabled: true)
        draft.boostAmountText = "250"
        XCTAssertTrue(draft.canSave)
    }

    func testBoostMessageChangeAloneCanSave() {
        var draft = makeDraft(chimeEnabled: true, boostEnabled: true)
        draft.boostMessage = "Thank you for the music."
        XCTAssertTrue(draft.canSave)
    }

    func testBoostSenderNameChangeAloneCanSave() {
        var draft = makeDraft(chimeEnabled: true, boostEnabled: true)
        draft.boostSenderName = "A listener"
        XCTAssertTrue(draft.canSave)
    }

    func testBoostAppNameChangeAloneCanSave() {
        var draft = makeDraft(chimeEnabled: true, boostEnabled: true)
        draft.boostAppName = "My App"
        XCTAssertTrue(draft.canSave)
    }

    func testMinimumPlaySecondsChangeAloneCanSave() {
        var draft = makeDraft(chimeEnabled: true, boostEnabled: true)
        draft.boostMinimumPlaySecondsText = "30"
        XCTAssertTrue(draft.canSave)
    }

    func testInvalidMinimumPlaySecondsTextDisablesSave() {
        var draft = makeDraft(chimeEnabled: true, boostEnabled: false)
        draft.boostMinimumPlaySecondsText = "601"
        XCTAssertFalse(draft.canSave)
    }

    func testInvalidMinimumPlaySecondsTextDisablesSaveWithOtherChanges() {
        var draft = makeDraft(chimeEnabled: true, boostEnabled: false)
        draft.boostMinimumPlaySecondsText = "abc"
        draft.chimeEnabled = false
        draft.boostEnabled = true
        XCTAssertFalse(draft.canSave)
    }

    func testInvalidAmountTextDisablesSave() {
        var draft = makeDraft(chimeEnabled: true, boostEnabled: false)
        draft.boostAmountText = "abc"
        XCTAssertFalse(draft.canSave)
    }

    func testInvalidAmountTextDisablesSaveWithOtherChanges() {
        var draft = makeDraft(chimeEnabled: true, boostEnabled: false)
        draft.boostAmountText = "0"
        draft.chimeEnabled = false
        draft.dailyLimit = .sats(2500)
        draft.boostEnabled = true
        draft.boostMessage = "Thank you"
        XCTAssertFalse(draft.canSave)
    }
}
