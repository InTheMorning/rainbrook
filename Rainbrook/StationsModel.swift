#if os(iOS)
import Foundation
import Observation
import MusicIndexFFI
import RainbrookCore

/// One station list supplies the rows, storage and playback results (ADR 0051).
@MainActor
@Observable
final class StationsModel {
    static let shared = StationsModel()
    private(set) var view: StationListView
    private var runner: ListRunner<StationIO>?
    private var observation: Task<Void, Never>?
    private var commands: Task<StationIO.View, Never>?
    private var revision: UInt64 = 0
    private var requestedPlay: String?
    private var requestedPlayRevision: UInt64 = 0
    private let store = StationStore()

    private init() {
        view = store.read(baseURL: MusicIndexClient.defaultBase, failed: Self.readFailed).view()
    }

    func configure(client: MusicIndexClient) {
        guard runner == nil else { return }
        let list = store.read(baseURL: client.base, failed: Self.readFailed)
        view = list.view()
        let runner = ListRunner(list: StationIO(model: list, store: store), http: client.http)
        self.runner = runner
        observation = Task { [weak self] in
            for await update in await runner.views {
                guard !Task.isCancelled, let self else { break }
                self.receive(update)
            }
        }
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
        guard update.revision > requestedPlayRevision else { return }
        if let play = update.result?.play, requestedPlay == play.id {
            requestedPlay = nil
            RadioPlayer.shared.playStation(play)
        } else if let id = requestedPlay, let row = view.rows.first(where: { $0.id == id }) {
            switch row.state {
            case .offAir:
                requestedPlay = nil
                RadioPlayer.shared.stationUnavailable("Off air")
            case .failed(let text):
                requestedPlay = nil
                RadioPlayer.shared.stationUnavailable(text)
            default: break
            }
        }
    }

    func cancelPlay() { requestedPlay = nil }

    func playSelected() async {
        guard let id = view.selected else { return }
        guard !Task.isCancelled, runner != nil else { return }
        requestedPlay = id
        requestedPlayRevision = revision
        await send(.play(id: id, nowMs: SearchListRunner.nowMs()))
        while requestedPlay == id, !Task.isCancelled {
            do { try await Task.sleep(for: .milliseconds(25)) }
            catch { return }
        }
    }
}
#endif
