#if os(iOS)
import Foundation
import Observation
import MusicIndexFFI
import RainbrookCore

/// One station list supplies the rows, storage and playback results (ADR 0058).
@MainActor
@Observable
final class StationsModel {
    static let shared = StationsModel()
    private(set) var view: StationListView
    private var runner: ListRunner<StationIO>?
    private var observation: Task<Void, Never>?
    private var commands: Task<StationIO.View, Never>?
    private var revision: UInt64 = 0
    /// It gives the times to send Close to the lib (ADR 0053, energy audit item D1).
    private var playRequest = StationPlayRequest()
    private let store = StationStore()

    private init() {
        view = StationList(baseUrl: defaultNode()).view(language: appLanguage)
    }

    func configure(client: MusicIndexClient) {
        guard runner == nil else { return }
        let list = store.read(baseURL: client.base, failed: Self.readFailed)
        view = list.view(language: appLanguage)
        let runner = ListRunner(list: StationIO(model: list, store: store), http: client.http)
        self.runner = runner
        observation = Task { [weak self] in
            for await update in await runner.views {
                guard !Task.isCancelled, let self else { break }
                self.receive(update)
            }
        }
    }

    func changeBase(_ base: URL) async {
        guard let runner else { return }
        playRequest.replaceList()
        let previous = commands
        let command = Task {
            _ = await previous?.value
            return await runner.changeStationBase(base)
        }
        commands = command
        receive(await command.value)
    }

    private static func readFailed(_ error: any Error) {
        PlaybackDiagnostics.record("Station storage could not be read: \(error)")
    }

    var selected: StationRow? { view.rows.first { $0.id == view.selected } }

    @discardableResult
    func send(_ event: StationEvent) async -> StationResult? {
        guard let runner else { return nil }
        let previous = commands
        let command = Task {
            _ = await previous?.value
            return await runner.stationSend(event)
        }
        commands = command
        let update = await command.value
        receive(update)
        return update.result
    }

    /// The station list shows. The lib reads the feed of each station, and again each 60 s until Close
    /// (musicindex ADR 0140 R-STATION-2).
    func open() async {
        playRequest.openList()
        await send(.open(nowMs: SearchListRunner.nowMs(), unixSecs: Self.unixSecs()))
    }

    private static func unixSecs() -> Int64 { Int64(Date().timeIntervalSince1970) }

    private func receive(_ update: StationIO.View) {
        if update.revision > revision {
            revision = update.revision
            view = update.stations
        }
        guard update.revision > playRequest.revision else { return }
        if let play = update.result?.play, playRequest.id == play.id {
            close(playRequest.finish())
            RadioPlayer.shared.playStation(play)
        } else if let id = playRequest.id, let row = view.rows.first(where: { $0.id == id }) {
            switch row.state {
            case .offAir:
                close(playRequest.finish())
                RadioPlayer.shared.stationUnavailable(appText("Off air"))
            case .failed(let text):
                close(playRequest.finish())
                RadioPlayer.shared.stationUnavailable(text)
            default: break
            }
        }
    }

    /// Ends the wait for a station play.
    func cancelPlay() { close(playRequest.cancel()) }

    /// The station list does not show now.
    func leaveList() { close(playRequest.leaveList()) }

    private func close(_ event: StationEvent?) {
        guard let event else { return }
        Task { await send(event) }
    }

    func playSelected() async {
        guard let id = view.selected else { return }
        guard !Task.isCancelled, runner != nil else { return }
        playRequest.start(id: id, revision: revision)
        await send(.play(id: id, nowMs: SearchListRunner.nowMs(), unixSecs: Self.unixSecs()))
        while playRequest.id == id, !Task.isCancelled {
            do { try await Task.sleep(for: .milliseconds(25)) }
            catch { return }
        }
    }
}
#endif
