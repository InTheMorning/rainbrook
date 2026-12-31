#if os(iOS)
import SwiftUI
import MusicIndexFFI
import UIKit
import RainbrookCore

struct PageHeaderView<Actions: View>: View {
    let kind: PageKind
    let title: String
    let isExplicit: Bool
    let subtitle: PageSubtitle?
    let cover: Cover?
    var entityArtwork: EntityCoverArtwork?
    let covers: [Cover]
    let metadata: String?
    var description: String? = nil
    var showsArtwork = true
    @Binding var titleVisible: Bool
    @ViewBuilder let actions: () -> Actions
    private var artIsRound: Bool { kind == .artist || kind == .curator }

    private var entity: ColorTokens.Pair {
        switch kind {
        case .artist: ColorTokens.artist
        case .release: ColorTokens.feed
        case .curator: ColorTokens.curator
        case .publicPlaylist, .personalPlaylist: ColorTokens.playlist
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            if showsArtwork {
                if let entityArtwork {
                    EntityArtworkView(artwork: entityArtwork, color: entity, size: 160, roundImage: artIsRound)
                } else if artIsRound {
                    BrowserArtwork(cover: cover, color: entity, size: 160).clipShape(Circle())
                } else {
                    BrowserArtwork(cover: cover, color: entity, size: 160)
                }
            }
            ExplicitTitle(title: Text(title).font(.title2.bold()).foregroundStyle(Color(token: ColorTokens.text)),
                          isExplicit: isExplicit)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .onGeometryChange(for: Bool.self) { geometry in
                    geometry.frame(in: .scrollView).maxY > 0
                } action: { titleVisible = $0 }
            if let subtitle, kind != .artist {
                PageSubtitleView(subtitle: subtitle)
            }
            if let metadata { Text(metadata).foregroundStyle(.textMuted) }
            actions()
                .environment(\.tintedButtonLook, .glowHeader)
                .padding(.horizontal, 16)
            if let description, !description.isEmpty {
                PageDescription(title: title, text: description).padding(.horizontal, 16)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(alignment: .top) {
            if showsArtwork { PageHeaderGlow(covers: covers, entity: entity).frame(height: 460) }
        }
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        // The glow is higher than this row. Without this, a header that scrolls back into view covers the next row.
        .zIndex(-1)
    }
}

private struct PageSubtitleView: View {
    let subtitle: PageSubtitle
    @Environment(\.openBrowserRoute) private var openRoute

    var body: some View {
        let values = HeaderLinkText(subtitle: subtitle)
        let label = Text(values.name).foregroundStyle(Color.accentColor)
            + Text(values.stateText).foregroundStyle(Color.textMuted)
        Group {
            if let route = values.route {
                Button { openRoute(route) } label: { label }
                    .buttonStyle(.plain)
            } else { label }
        }
        // A line with no link has the same height, so the page does not move when the answer of the index adds the link.
        .frame(minHeight: 44)
        .accessibilityHint(values.helpText)
    }
}

struct PageActionRow<Right: View>: View {
    @AppStorage(QueueSettings.playButtonKey) private var action = PlayButtonAction.play
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let playState: PagePlay
    var loading = false
    let play: (PlayButtonAction) -> Void
    let shuffle: () -> Void
    @ViewBuilder let right: () -> Right

    private var disabled: Bool { playState != .available || loading }

    var body: some View {
        if playState != .none, dynamicTypeSize.isAccessibilitySize {
            // "Add to Queue" does not fit between the two round buttons at these sizes.
            VStack(spacing: 12) {
                playButton.buttonBorderShape(.roundedRectangle(radius: 24))
                // The right button can have a count below its circle. The top alignment keeps the two circles in one line.
                HStack(alignment: .top) {
                    PageShuffleButton(disabled: disabled, action: shuffle).frame(minHeight: 64)
                    Spacer(minLength: 12)
                    rightButton
                }
            }
        } else {
            HStack {
                if playState != .none {
                    PageShuffleButton(disabled: disabled, action: shuffle)
                    Spacer(minLength: 12)
                    playButton
                    Spacer(minLength: 12)
                } else {
                    Spacer()
                }
                rightButton
                if playState == .none { Spacer() }
            }
        }
    }

    private var rightButton: some View {
        right().fixedSize(horizontal: false, vertical: true).frame(width: 64).frame(minHeight: 64)
    }

    private var playButton: some View {
        Menu {
            ForEach(PlayButtonAction.allCases, id: \.self) { choice in
                Button { play(choice) } label: {
                    Label(choice.title, systemImage: choice.symbol)
                }
            }
        } label: {
            PagePlayLabel(title: action.title, symbol: action.symbol, loading: loading)
        } primaryAction: {
            play(action)
        }
        .menuOrder(.fixed)
        .menuIndicator(.hidden)
        .buttonStyle(.borderedProminent)
        .disabled(disabled)
        .accessibilityIdentifier("pagePlayButton")
        .accessibilityActions {
            if !disabled {
                ForEach(PlayButtonAction.allCases, id: \.self) { choice in
                    Button(choice.title) { play(choice) }
                }
            }
        }
    }
}

struct PageShuffleButton: View {
    let disabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "shuffle").frame(width: 44, height: 44)
        }
        .buttonStyle(.round)
        .accessibilityLabel("Shuffle")
        .disabled(disabled)
        .frame(width: 64)
    }
}

struct PagePlayButton: View {
    let title: String
    let playState: PagePlay
    let loading: Bool
    let play: () -> Void

    var body: some View {
        Button(action: play) {
            PagePlayLabel(title: title, symbol: "play.fill", loading: loading)
        }
        .buttonStyle(.borderedProminent)
        .disabled(playState != .available || loading)
    }
}

private struct PagePlayLabel: View {
    let title: String
    let symbol: String
    let loading: Bool

    var body: some View {
        HStack {
            if loading { ProgressView().tint(Color.onAccent) }
            Label {
                Text(title)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: symbol)
            }
            .labelStyle(.titleAndIcon)
        }
        .frame(minWidth: 100, minHeight: 44)
        .foregroundStyle(Color.onAccent)
    }
}

struct PageHeaderMenu: View {
    /// The page items of the crate, and the two actions that only a private release page has.
    private enum Row: Hashable {
        case page(PageMenuItem), copyURL, removeFromLibrary
    }

    let actions: PageActions
    /// nil for a page with no **Auto-boost**.
    var overrideTitle: String?
    /// nil for a page with no Reverse: a short list and a personal playlist (musicindex ADR 0054 R-LIST-14).
    var reverse: PageReverseItem?
    var following: Bool? = nil
    var canReport = false
    /// ADR 0045 item 18: **Copy RSS URL** of a private item, after **Add to Playlist…**.
    var copyURL: (() -> Void)?
    var removeFromLibrary: (() -> Void)?
    let perform: (PageMenuItem) -> Void

    private var rows: [Row] {
        let items = actions.menu.filter {
            switch $0 {
            case .share: false
            case .autoBoost: overrideTitle != nil
            case .reverseOrder: reverse != nil
            case .follow: following != nil
            case .report: canReport
            default: true
            }
        }
        var rows = items.map(Row.page)
        if copyURL != nil {
            let trackActions: [PageMenuItem] = [.playNext, .addToQueue, .download, .stopDownloads, .removeDownloads, .addToPlaylist]
            rows.insert(.copyURL, at: items.prefix { trackActions.contains($0) }.count)
        }
        if removeFromLibrary != nil { rows.insert(.removeFromLibrary, at: rows.last == .page(.report) ? rows.count - 1 : rows.count) }
        return rows
    }

    var body: some View {
        let rows = rows
        if !rows.isEmpty {
            Menu {
                ForEach(rows, id: \.self) { row in
                    switch row {
                    case .page(let item): button(item)
                    case .copyURL:
                        Button { copyURL?() } label: { ActionLabel(PrivateFeedText.copyURL, glyph: PageMenuGlyph.copyURL) }
                    case .removeFromLibrary:
                        Button(role: .destructive) { removeFromLibrary?() } label: {
                            ActionLabel(appText("Remove from Library"), glyph: PageMenuGlyph.removePrivateFromLibrary)
                        }
                    }
                }
                // musicindex ADR 0154 R-SLIDEICON-2 item 2: a glyph has the text color of the menu.
                .tint(.primary)
                // The top bar gives the large scale, but a system menu draws its SF Symbols with the medium scale.
                .imageScale(.medium)
            } label: { Image(systemName: "ellipsis") }
            .accessibilityLabel("More")
            .menuOrder(.fixed)
        }
    }

    @ViewBuilder
    private func button(_ item: PageMenuItem) -> some View {
        let glyph = PageMenuGlyph.glyph(item)
        if item == .report {
            Button { perform(item) } label: { ReportMenuLabel() }
        } else if item == .removeFromLibrary {
            Button(role: .destructive) { perform(item) } label: { ActionLabel(appText("Remove from Library"), glyph: glyph) }
        } else if item == .reverseOrder, let reverse {
            // The toggle shows the check mark and states its value (ADR 0054 R-LIST-14 item 2).
            Toggle(isOn: Binding(get: { reverse.isOn }, set: { _ in perform(item) })) { ActionLabel(reverse.title, glyph: glyph) }
                .accessibilityLabel(reverse.accessibleName)
        } else if item == .follow, let following {
            Toggle(isOn: Binding(get: { following }, set: { _ in perform(item) })) {
                ActionLabel(pageFollowWord(following: following, language: appLanguage), glyph: glyph)
            }
        } else if let title = title(item) {
            Button { perform(item) } label: { ActionLabel(title, glyph: glyph) }
        }
    }

    private func title(_ item: PageMenuItem) -> String? {
        switch item {
        case .playNext: appText("Play Next")
        case .addToQueue: appText("Add to Queue")
        case .addToLibrary: appText("Add to Library")
        case .download: actions.downloadWord
        case .stopDownloads: actions.stopDownloadsWord
        case .removeDownloads: actions.removeDownloadsWord
        case .addToPlaylist: appText("Add to Playlist…")
        case .autoBoost: overrideTitle
        case .supportLinks: appText("Support links")
        case .select: appText("Select")
        case .reverseOrder: reverse?.title ?? appText("Reverse")
        case .follow: pageFollowWord(following: following ?? false, language: appLanguage)
        case .share: appText("Share")
        case .removeFromLibrary, .report: nil
        }
    }
}

private struct PageDescription: View {
    let title: String
    let text: String
    @State private var showingFullText = false
    @State private var fullHeight: CGFloat = 0
    @State private var limitedHeight: CGFloat = 0
    @State private var moreWidth: CGFloat = 0

    private var isTruncated: Bool { fullHeight > limitedHeight + 1 }

    var body: some View {
        Button { showingFullText = true } label: {
            Text(text)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { limitedHeight = $0 }
                .background {
                    Text(text).fixedSize(horizontal: false, vertical: true)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { fullHeight = $0 }
                        .hidden()
                }
                // The header glow is behind this text, so no fill color can hide the end of the text.
                // The mask fades the end of the last line and keeps a clear space for MORE.
                .mask {
                    if isTruncated {
                        VStack(spacing: 0) {
                            Rectangle()
                            HStack(spacing: 0) {
                                Rectangle()
                                LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                                    .frame(width: 32)
                                Color.clear.frame(width: moreWidth + 4)
                            }
                            .frame(height: limitedHeight / 2)
                        }
                    } else {
                        Rectangle()
                    }
                }
                .overlay(alignment: .bottomTrailing) {
                    if isTruncated {
                        Text("MORE").font(.caption.bold())
                            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { moreWidth = $0 }
                            .accessibilityHidden(true)
                    }
                }
        }
        .buttonStyle(.plain)
        .foregroundStyle(.textMuted)
        .sheet(isPresented: $showingFullText) {
            NavigationStack {
                ScrollView { Text(text).frame(maxWidth: .infinity, alignment: .leading).padding() }
                    .navigationTitle(title)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Close") { showingFullText = false }
                        }
                    }
            }
        }
    }
}

private struct PageHeaderGlow: View {
    let covers: [Cover]
    let entity: ColorTokens.Pair
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var glow: (shown: HeaderGlow.Shown?, images: [URL: UIImage])
    @State private var grain = GrainImage.image

    init(covers: [Cover], entity: ColorTokens.Pair) {
        self.covers = covers
        self.entity = entity
        glow = (covers.isEmpty ? HeaderGlow.next(samples: [:], candidates: []) : nil, [:])
    }

    private var candidates: [Cover] {
        var seen = Set<URL>()
        return Array(covers.filter { seen.insert($0.url).inserted }.prefix(ColorTokens.glowCandidates))
    }

    var body: some View {
        let candidates = candidates
        let dark = colorScheme == .dark
        let opacity = glow.shown?.layer.map { HeaderGlow.opacity(layer: $0, entity: entity, dark: dark) }
            ?? HeaderGlow.safeOpacity(dark: dark)
        GeometryReader { geometry in
            ZStack {
                if let shown = glow.shown {
                    GlowArt(shown: shown, images: glow.images, entity: entity)
                        .frame(width: geometry.size.width - 2 * HeaderGlow.Style.insetHorizontal,
                               height: geometry.size.height - HeaderGlow.Style.insetTop - HeaderGlow.Style.insetBottom)
                        .blur(radius: ColorTokens.glowBlur)
                        .saturation(ColorTokens.glowSaturate)
                        .opacity(opacity)
                        .offset(y: (HeaderGlow.Style.insetTop - HeaderGlow.Style.insetBottom) / 2)
                }
                LinearGradient(stops: [
                    .init(color: Color(uiColor: .systemBackground).opacity(
                        dark ? ColorTokens.glowVeilTop.dark / 100 : ColorTokens.glowVeilTop.light / 100), location: 0),
                    .init(color: Color(uiColor: .systemBackground).opacity(
                        dark ? ColorTokens.glowVeilMid.dark / 100 : ColorTokens.glowVeilMid.light / 100),
                          location: ColorTokens.glowVeilMidStop / 100),
                    .init(color: Color(uiColor: .systemBackground), location: 1)
                ], startPoint: .top, endPoint: .bottom)
                if !reduceTransparency, let tile = grain {
                    Image(uiImage: tile).resizable(resizingMode: .tile)
                        .blendMode(.overlay)
                        .opacity(ColorTokens.grainOpacity(dark: dark, reduceTransparency: reduceTransparency))
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .clipped()
        }
        .task(id: reduceTransparency) { if !reduceTransparency { grain = await GrainImage.load() } }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
        .task(id: candidates) { await loadGlow(for: candidates) }
    }

    private func loadGlow(for candidates: [Cover]) async {
        let samples = await withTaskGroup(of: (URL, HeaderGlow.Sample?).self) { group in
            for cover in candidates {
                group.addTask { (cover.url, await ArtworkLoader.shared.sample(for: cover)) }
            }
            var results: [URL: HeaderGlow.Sample] = [:]
            for await (url, sample) in group {
                results[url] = sample
                // A header with no glow shows its first cover and does not wait for the other samples.
                if glow.shown == nil, sample != nil, url == candidates.first?.url {
                    await showGlow(samples: [:], candidates: candidates)
                }
            }
            return results
        }
        await showGlow(samples: samples, candidates: candidates)
    }

    /// Replaces the glow in one update when each image of the next glow is loaded. If not, the current glow stays.
    private func showGlow(samples: [URL: HeaderGlow.Sample], candidates: [Cover]) async {
        guard !Task.isCancelled else { return }
        let next = HeaderGlow.next(samples: samples, candidates: candidates.map(\.url))
        var loaded = glow.images
        for cover in candidates where next.urls.contains(cover.url) && loaded[cover.url] == nil {
            loaded[cover.url] = await ArtworkLoader.shared.cover(CoverRequest(cover: cover, side: CoverSide.glow))
            guard !Task.isCancelled else { return }
        }
        let shown = HeaderGlow.ready(current: glow.shown, next: next, loaded: Set(loaded.keys))
        let urls = shown?.urls ?? []
        glow = (shown, loaded.filter { urls.contains($0.key) })
    }
}

private struct GlowArt: View {
    let shown: HeaderGlow.Shown
    let images: [URL: UIImage]
    let entity: ColorTokens.Pair

    private var fallback: UIImage? { shown.urls.first.flatMap { images[$0] } }

    var body: some View {
        GeometryReader { geometry in
            switch shown.layer {
            case .art:
                HStack(spacing: 0) {
                    ForEach(shown.urls, id: \.self) { url in
                        if let image = images[url] {
                            GlowImage(image: image).frame(width: geometry.size.width / CGFloat(shown.urls.count))
                        }
                    }
                }
            case .muted:
                ZStack {
                    Color(token: entity).opacity(ColorTokens.glowMutedEntityPercent / 100)
                    if let fallback {
                        GlowImage(image: fallback).opacity(ColorTokens.glowMutedArtOpacity).blendMode(.luminosity)
                    }
                }
            case .tint:
                Color(token: entity).opacity(ColorTokens.glowTintOpacity)
            case nil:
                if let fallback { GlowImage(image: fallback) }
            }
        }
    }
}

private struct GlowImage: View {
    let image: UIImage

    var body: some View {
        GeometryReader { geometry in
            Image(uiImage: image).resizable().scaledToFill()
                .frame(width: geometry.size.width, height: geometry.size.height).clipped()
        }
    }
}

/// The computation of the grain is slow in a Debug build, so it runs away from the main thread. The header shows with no
/// grain until the image is ready. Each subsequent page has the image from its start.
@MainActor
private enum GrainImage {
    private(set) static var image: UIImage?
    private static var computation: Task<UIImage?, Never>?

    static func load() async -> UIImage? {
        if let image { return image }
        let task = computation ?? Task.detached(priority: .utility) { make() }
        computation = task
        image = await task.value
        return image
    }

    private nonisolated static func make() -> UIImage? {
        guard let pixels = GrainTile.pixels(svg: GrainTile.svg),
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let provider = CGDataProvider(data: Data(pixels.rgba) as CFData),
              let image = CGImage(width: pixels.width, height: pixels.height, bitsPerComponent: 8,
                                  bitsPerPixel: 32, bytesPerRow: pixels.width * 4, space: space,
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { return nil }
        return UIImage(cgImage: image, scale: 1, orientation: .up)
    }
}

/// Opens a page in the navigation stack of the tab. `BrowserTabRoot` sets it.
/// A closure has no equality, so a new one in the environment draws each reader again, and an open menu then pulses. The
/// comparison uses `owner`, the view that sets the action. The action must read only the state of that view.
struct OpenBrowserRoute: Equatable {
    var owner = ""
    var action: @MainActor @Sendable (BrowserRoute) -> Void = { _ in }

    @MainActor func callAsFunction(_ route: BrowserRoute) { action(route) }

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.owner == rhs.owner }
}

private struct OpenBrowserRouteKey: EnvironmentKey {
    static let defaultValue = OpenBrowserRoute()
}

extension EnvironmentValues {
    var openBrowserRoute: OpenBrowserRoute {
        get { self[OpenBrowserRouteKey.self] }
        set { self[OpenBrowserRouteKey.self] = newValue }
    }
}
#endif
