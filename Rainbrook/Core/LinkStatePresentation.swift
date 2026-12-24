import MusicIndexFFI

public func rowLinkMarker(state: LinkState?, hollow: Bool) -> LinkMarker {
    state.map { linkStateView(state: $0, language: appLanguage).marker } ?? (hollow ? .hollow : .filled)
}

public struct HeaderLinkText: Equatable, Sendable {
    public let name: String
    public let stateText: String
    public let helpText: String
    public let route: BrowserRoute?

    public init(subtitle: PageSubtitle) {
        name = subtitle.text
        route = subtitle.link?.route
        helpText = subtitle.state.map { linkStateView(state: $0, language: appLanguage).helpText } ?? ""
        switch subtitle.state {
        case .some(let state) where state == .roleFromRelease || state == .claim:
            let line = linkRowText(state: state, roleWord: subtitle.text, language: appLanguage)
            stateText = String(line.dropFirst(subtitle.text.count))
        default:
            stateText = ""
        }
    }
}
