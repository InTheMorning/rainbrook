#if os(iOS)
import SwiftUI
import MusicIndexFFI
import UIKit
import RainbrookCore

struct PageHeaderView<Actions: View>: View {
    let kind: PageKind
    let title: String
    let subtitle: PageSubtitle?
    let cover: Cover?
    let covers: [Cover]
    var typeWord: String?
    @ViewBuilder let actions: () -> Actions
    @State private var actionsWidth: CGFloat = 0
    @Environment(\.openBrowserRoute) private var openRoute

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
            if artIsRound {
                BrowserArtwork(cover: cover, color: entity, size: 160).clipShape(Circle())
            } else {
                BrowserArtwork(cover: cover, color: entity, size: 160)
            }
            HStack {
                if kind == .personalPlaylist {
                    Image(systemName: "lock.fill").font(.caption).accessibilityHidden(true)
                } else {
                    Circle().fill(Color(token: entity)).frame(width: ColorTokens.typeDotSize, height: ColorTokens.typeDotSize).accessibilityHidden(true)
                }
                if let word = typeWord {
                    Text(word).font(.caption.bold())
                }
            }
            .foregroundStyle(Color(token: ColorTokens.text))
            Text(title).font(.title2.bold()).multilineTextAlignment(.center)
                .foregroundStyle(Color(token: ColorTokens.text))
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                if let route = subtitle.link?.route {
                    // A NavigationLink in a List row fills the row and gets a disclosure arrow. The header row has
                    // no insets, so the link went to the edges of the screen (operator screenshot, 2026-12-06).
                    Button { openRoute(route) } label: { Text(subtitle.text).underline() }
                        .buttonStyle(.plain)
                        .frame(minHeight: 44)
                        .foregroundStyle(Color(token: ColorTokens.textMuted))
                } else {
                    Text(subtitle.text).foregroundStyle(Color(token: ColorTokens.textMuted))
                }
            }
            ScrollView(.horizontal) {
                HStack(spacing: 10) { actions() }
                    .buttonStyle(.tinted)
                    .environment(\.tintedButtonLook, .glowHeader)
                    .labelStyle(.titleAndIcon)
                    .padding(.horizontal, 16)
                    .frame(minWidth: actionsWidth)
            }
            .scrollIndicators(.hidden)
            .background {
                GeometryReader { geometry in
                    Color.clear
                        .onAppear { actionsWidth = geometry.size.width }
                        .onChange(of: geometry.size.width) { _, width in actionsWidth = width }
                }
            }
        }
        // The text token goes on the type line and the title only. On the container it replaced the label colour of
        // each bordered action, and the Play label was black on the accent (2.8:1, operator screenshot, 2026-12-09).
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(alignment: .top) {
            PageHeaderGlow(covers: covers, entity: entity).frame(height: 460)
        }
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        // The glow is higher than this row. Without this, a header that scrolls back into view covers the next row.
        .zIndex(-1)
    }
}

private struct PageHeaderGlow: View {
    let covers: [Cover]
    let entity: ColorTokens.Pair
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var samples: [URL: HeaderGlow.Sample] = [:]

    private var candidates: [Cover] {
        var seen = Set<URL>()
        return Array(covers.filter { seen.insert($0.url).inserted }.prefix(ColorTokens.glowCandidates))
    }

    var body: some View {
        let dark = colorScheme == .dark
        let layer = HeaderGlow.layer(samples: samples, candidates: candidates.map(\.url))
        let opacity = layer.map { HeaderGlow.opacity(layer: $0, entity: entity, dark: dark) }
            ?? HeaderGlow.safeOpacity(dark: dark)
        GeometryReader { geometry in
            ZStack {
                GlowArt(layer: layer, covers: candidates, entity: entity)
                    .frame(width: geometry.size.width - 2 * HeaderGlow.Style.insetHorizontal,
                           height: geometry.size.height - HeaderGlow.Style.insetTop - HeaderGlow.Style.insetBottom)
                    .blur(radius: ColorTokens.glowBlur)
                    .saturation(ColorTokens.glowSaturate)
                    .opacity(opacity)
                    .offset(y: (HeaderGlow.Style.insetTop - HeaderGlow.Style.insetBottom) / 2)
                LinearGradient(stops: [
                    .init(color: Color(uiColor: .systemBackground).opacity(
                        dark ? ColorTokens.glowVeilTop.dark / 100 : ColorTokens.glowVeilTop.light / 100), location: 0),
                    .init(color: Color(uiColor: .systemBackground).opacity(
                        dark ? ColorTokens.glowVeilMid.dark / 100 : ColorTokens.glowVeilMid.light / 100),
                          location: ColorTokens.glowVeilMidStop / 100),
                    .init(color: Color(uiColor: .systemBackground), location: 1)
                ], startPoint: .top, endPoint: .bottom)
                if !reduceTransparency, let tile = GrainImage.image {
                    Image(uiImage: tile).resizable(resizingMode: .tile)
                        .blendMode(.overlay)
                        .opacity(ColorTokens.grainOpacity(dark: dark, reduceTransparency: reduceTransparency))
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .clipped()
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
        .task(id: candidates) {
            samples = [:]
            for cover in candidates {
                let sample = await ArtworkLoader.shared.sample(for: cover)
                guard !Task.isCancelled else { return }
                if let sample { samples[cover.url] = sample }
            }
        }
    }
}

private struct GlowArt: View {
    let layer: HeaderGlow.Layer?
    let covers: [Cover]

    private var fallback: Cover? { covers.first }
    let entity: ColorTokens.Pair

    var body: some View {
        GeometryReader { geometry in
            switch layer {
            case .art(let urls, _):
                HStack(spacing: 0) {
                    ForEach(urls, id: \.self) { url in
                        if let cover = covers.first(where: { $0.url == url }) {
                            GlowImage(cover: cover).frame(width: geometry.size.width / CGFloat(urls.count))
                        }
                    }
                }
            case .muted:
                ZStack {
                    Color(token: entity).opacity(ColorTokens.glowMutedEntityPercent / 100)
                    if let fallback {
                        GlowImage(cover: fallback).opacity(ColorTokens.glowMutedArtOpacity).blendMode(.luminosity)
                    }
                }
            case .tint:
                Color(token: entity).opacity(ColorTokens.glowTintOpacity)
            case nil:
                if let fallback { GlowImage(cover: fallback) }
            }
        }
    }
}

private struct GlowImage: View {
    let cover: Cover
    @State private var image: UIImage?
    @State private var loadedCover: Cover?

    var body: some View {
        GeometryReader { geometry in
            if let image, loadedCover == cover {
                Image(uiImage: image).resizable().scaledToFill()
                    .frame(width: geometry.size.width, height: geometry.size.height).clipped()
            }
        }
        .task(id: cover) {
            let loaded = await ArtworkLoader.shared.cover(CoverRequest(cover: cover, side: CoverSide.glow))
            guard !Task.isCancelled else { return }
            image = loaded
            loadedCover = cover
        }
    }
}

private enum GrainImage {
    static let image: UIImage? = {
        guard let pixels = GrainTile.pixels(svg: GrainTile.svg),
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let provider = CGDataProvider(data: Data(pixels.rgba) as CFData),
              let image = CGImage(width: pixels.width, height: pixels.height, bitsPerComponent: 8,
                                  bitsPerPixel: 32, bytesPerRow: pixels.width * 4, space: space,
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { return nil }
        return UIImage(cgImage: image, scale: 1, orientation: .up)
    }()
}

/// Opens a page in the navigation stack of the tab. `BrowserTabRoot` sets it.
struct OpenBrowserRoute {
    var action: @MainActor @Sendable (BrowserRoute) -> Void = { _ in }

    @MainActor func callAsFunction(_ route: BrowserRoute) { action(route) }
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
