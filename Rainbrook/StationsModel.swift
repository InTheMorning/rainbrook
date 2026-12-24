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
    /// ADR 0053, energy audit item D1: the end of this wait sends Close to the lib.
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
        playRequest.finish()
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

    func open() async { await send(.open(nowMs: SearchListRunner.nowMs())) }

    private func receive(_ update: StationIO.View) {
        if update.revision > revision {
            revision = update.revision
            view = update.stations
        }
        guard update.revision > playRequest.revision else { return }
        if let play = update.result?.play, playRequest.id == play.id {
            playRequest.finish()
            RadioPlayer.shared.playStation(play)
        } else if let id = playRequest.id, let row = view.rows.first(where: { $0.id == id }) {
            switch row.state {
            case .offAir:
                playRequest.finish()
                RadioPlayer.shared.stationUnavailable(appText("Off air"))
            case .failed(let text):
                playRequest.finish()
                RadioPlayer.shared.stationUnavailable(text)
            default: break
            }
        }
    }

    /// Ends the wait for a station play. A wait that ran sends Close, so that the lib read and its retry end.
    func cancelPlay() {
        guard let event = playRequest.cancel() else { return }
        Task { await send(event) }
    }

    /// The app leaves the station list. Close ends the feed reads of the list, unless a play waits.
    func leaveList() {
        guard let event = playRequest.leaveList() else { return }
        Task { await send(event) }
    }

    func playSelected() async {
        guard let id = view.selected else { return }
        guard !Task.isCancelled, runner != nil else { return }
        playRequest.start(id: id, revision: revision)
        await send(.play(id: id, nowMs: SearchListRunner.nowMs()))
        while playRequest.id == id, !Task.isCancelled {
            do { try await Task.sleep(for: .milliseconds(25)) }
            catch { return }
        }
    }
}
#endif
