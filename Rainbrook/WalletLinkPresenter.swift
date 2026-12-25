#if os(iOS)
import Combine
import SwiftUI
import UIKit
import RainbrookCore

/// Shows the questions of a `nostr+walletconnect` link. ADR 0007 §Connection link.
///
/// A link can arrive while a sheet or a dialog is open. The alerts thus have a window of their own above the app.
@MainActor
final class WalletLinkPresenter {
    static let shared = WalletLinkPresenter()

    /// Sends a value after a link connected a wallet. Each screen that shows the wallet reads the store again.
    let connected = PassthroughSubject<Void, Never>()

    private let link = WalletLink(store: WalletStore(secrets: KeychainSecretStore()))
    private var window: UIWindow?

    /// A link that arrives while a question is open has no effect.
    func open(_ url: URL) {
        guard window == nil,
              let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first
        else { return }
        let host = AlertHost()
        let window = AlertWindow(windowScene: scene)
        window.windowLevel = .alert
        window.tintColor = UIColor(Color(token: ColorTokens.accent))
        window.rootViewController = host
        window.makeKeyAndVisible()
        self.window = window
        Task {
            await host.appeared()
            let result = await link.open(url) { question in
                await self.show(title: question.title, message: question.message, action: question.action,
                                style: question.replacesWallet ? .destructive : .default, canCancel: true)
            }
            if result == .connected { connected.send() }
            switch result {
            case .connected:
                _ = await show(title: appText("Wallet connected"), message: nil, action: appText("OK"))
            case .incorrectLink(let message):
                _ = await show(title: appText("This is not a wallet connection link."), message: message,
                               action: appText("OK"))
            case .failed(let message):
                _ = await show(title: appText("The wallet is not connected"), message: message, action: appText("OK"))
            case .cancelled:
                break
            }
            window.isHidden = true
            self.window = nil
        }
    }

    /// Shows one alert, and gives yes when the listener selects the action.
    private func show(
        title: String, message: String?, action: String, style: UIAlertAction.Style = .default, canCancel: Bool = false
    ) async -> Bool {
        guard let root = window?.rootViewController else { return false }
        return await withCheckedContinuation { continuation in
            let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
            if canCancel {
                alert.addAction(UIAlertAction(title: appText("Cancel"), style: .cancel) { _ in
                    continuation.resume(returning: false)
                })
            }
            alert.addAction(UIAlertAction(title: action, style: style) { _ in continuation.resume(returning: true) })
            root.present(alert, animated: true)
            // UIKit can refuse to show an alert. Then no button can give the answer.
            if root.presentedViewController !== alert { continuation.resume(returning: false) }
        }
    }
}

/// A window with no alert passes each touch to the app below it.
private final class AlertWindow: UIWindow {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        rootViewController?.presentedViewController == nil ? nil : super.hitTest(point, with: event)
    }
}

/// UIKit does not show an alert on a controller that is not on the screen. A new window needs some time for that.
private final class AlertHost: UIViewController {
    private var hasAppeared = false
    private var waiting: CheckedContinuation<Void, Never>?

    func appeared() async {
        guard !hasAppeared else { return }
        await withCheckedContinuation { waiting = $0 }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        hasAppeared = true
        waiting?.resume()
        waiting = nil
    }
}
#endif
