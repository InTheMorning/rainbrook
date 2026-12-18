import Foundation
import MusicIndexFFI

/// The fixed data of the UI tests (UI check task 003). With the launch argument, a debug build removes the stored
/// data of the app and stores one test station, so each device and each run shows the same screens.
///
/// The station uses the reserved `.invalid` host (RFC 2606), so it does not reach a live station.
public enum UITestLaunchData {
    /// The launch argument that the UI tests give.
    public static let argument = "-RainbrookUITestData"
    public static let stationID = "a1a1a1a1-0000-4000-8000-000000000001"
    public static let stationName = "Test Station"
    public static let stationStream = "https://test-station.invalid/stream"
    /// The index address of the UI tests. Each index read fails in the same way on each machine, so the screens
    /// do not depend on the index. The UI tests give it with `-rainbrook.musicIndexAPIBase`
    /// (`MusicIndexClient.baseArgumentKey`).
    public static let indexBase = "https://index.invalid"

    /// The start of the identifier that the app gives its window with the test data. The UI test reads the device
    /// state from it.
    public static let stateIdentifierPrefix = "rainbrook-ui-test-state"

    /// The device state that the audit baseline needs: the text size L, Light Mode and no Reduce Transparency.
    public static let expectedStateIdentifier = stateIdentifier(
        contentSize: "UICTContentSizeCategoryL", dark: false, reduceTransparency: false
    )

    /// The window identifier that tells the UI test the device state that the app reads. The audit results change
    /// with each of these values, so the UI test stops when one is not the expected value (UI check task 003).
    public static func stateIdentifier(contentSize: String, dark: Bool, reduceTransparency: Bool) -> String {
        "\(stateIdentifierPrefix) size=\(contentSize) appearance=\(dark ? "dark" : "light") "
            + "reduceTransparency=\(reduceTransparency ? "on" : "off")"
    }

    /// Tells if the launch arguments ask for the test data.
    public static func isRequested(_ arguments: [String]) -> Bool {
        arguments.contains(argument)
    }

    /// Removes the stored settings of `domain` and the contents of `folders`, then stores the one test station as
    /// the selected station. The folders stay, so each store can write into them again.
    public static func reset(defaults: UserDefaults, domain: String, folders: [URL], fileManager: FileManager = .default) {
        defaults.removePersistentDomain(forName: domain)
        for folder in folders {
            let contents = (try? fileManager.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            for item in contents { try? fileManager.removeItem(at: item) }
        }
        let store = StationStore(defaults: defaults)
        let list = store.read(baseURL: MusicIndexClient.defaultBase)
        _ = list.update(event: .addTyped(
            id: stationID, name: stationName, stream: stationStream, alternateStream: "", trackInfo: ""
        ))
        _ = list.update(event: .select(id: stationID))
        store.save(list)
    }
}
