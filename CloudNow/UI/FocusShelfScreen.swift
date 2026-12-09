import SwiftUI
import UIKit

// MARK: - Model

/// One shelf of games (for example All, Favorites, Recently Played) shown by ``FocusShelfScreen``.
struct FocusShelfSection: Identifiable {
    let id: String
    let title: String
    let games: [GameInfo]
    var badge: String?
}

/// A button shown under the focused game's title. The first prominent action is drawn filled.
struct FocusShelfAction: Identifiable {
    let id: String
    let title: String
    let systemImage: String
    var isProminent = false
    var isEnabled = true
    let perform: () -> Void
}

// MARK: - Screen

/// BeezlesCloud's calm focus shelf, used by Home and Library.
///
/// The focused card stays centred while the row slides under it; neighbours shrink and dim.
/// The focused game's artwork is blurred behind the screen and its art colour tints a soft glow.
/// Left and right move through the shelf, L1/R1 switch shelves, Select opens the game.
struct FocusShelfScreen<Accessory: View>: View {
    let sections: [FocusShelfSection]
    let emptyMessage: String
    let actions: (GameInfo, [GameInfo]) -> [FocusShelfAction]
    let onOpen: (GameInfo, [GameInfo]) -> Void
    let accessory: Accessory

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sectionID: String?
    @State private var selection: [String: String] = [:]
    @State private var accent: Color = .white
    @FocusState private var focus: FocusTarget?

    /// Room for the GFN menu and tab bar, which stay on screen above a shelf that never scrolls.
    /// Overlapping them confuses the focus engine's choice of the next button.
    private static var tabBarClearance: CGFloat {
        64
    }

    private enum FocusTarget: Hashable {
        case section(String)
        case action(String)
        case shelf
    }

    init(
        sections: [FocusShelfSection],
        emptyMessage: String,
        actions: @escaping (GameInfo, [GameInfo]) -> [FocusShelfAction],
        onOpen: @escaping (GameInfo, [GameInfo]) -> Void,
        @ViewBuilder accessory: () -> Accessory
    ) {
        self.sections = sections
        self.emptyMessage = emptyMessage
        self.actions = actions
        self.onOpen = onOpen
        self.accessory = accessory()
    }

    // MARK: Derived state

    private var currentSection: FocusShelfSection? {
        sections.first { $0.id == sectionID } ?? sections.first
    }

    private var games: [GameInfo] {
        currentSection?.games ?? []
    }

    private var currentIndex: Int {
        guard let section = currentSection,
              let id = selection[section.id],
              let index = games.firstIndex(where: { $0.id == id })
        else { return 0 }
        return index
    }

    private var currentGame: GameInfo? {
        games.indices.contains(currentIndex) ? games[currentIndex] : nil
    }

    private var slideAnimation: Animation? {
        reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.88)
    }

    // MARK: Body

    var body: some View {
        let game = currentGame

        ZStack(alignment: .topLeading) {
            FocusShelfBackdrop(game: game, accent: accent)

            VStack(alignment: .leading, spacing: 0) {
                accessory

                sectionTabs
                    .padding(.bottom, 22)

                if let game {
                    header(for: game)
                }

                Spacer(minLength: 0)

                if games.isEmpty {
                    Text(emptyMessage)
                        .font(.system(size: 26, weight: .medium))
                        .foregroundStyle(.white.opacity(0.6))
                        .frame(maxWidth: .infinity, minHeight: FocusShelfCarousel.height)
                } else {
                    shelf
                }
            }
            .padding(.top, Self.tabBarClearance)
            .padding(.horizontal, 40)
            .padding(.bottom, 10)
        }
        .defaultFocus($focus, .shelf)
        .task(id: game?.id) {
            await updateAccent(for: game)
        }
        .onChange(of: focus) { _, newFocus in
            if case let .section(id)? = newFocus, let section = sections.first(where: { $0.id == id }) {
                select(section)
            }
        }
    }

    // MARK: Sections

    private var sectionTabs: some View {
        HStack(spacing: 8) {
            ForEach(sections) { section in
                Button {
                    focus = .shelf
                } label: {
                    FocusShelfTabLabel(
                        title: section.title,
                        count: section.games.count,
                        isSelected: section.id == currentSection?.id
                    )
                }
                .buttonStyle(FocusShelfTabStyle())
                .focusEffectDisabled()
                .focused($focus, equals: .section(section.id))
            }
        }
        .focusSection()
    }

    private func header(for game: GameInfo) -> some View {
        HStack(alignment: .top, spacing: 64) {
            VStack(alignment: .leading, spacing: 14) {
                Text(game.title)
                    .font(.system(size: 76, weight: .heavy))
                    .tracking(-1.5)
                    .lineLimit(2)
                    .minimumScaleFactor(0.55)
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.45), radius: 24, y: 8)

                metaLine(for: game)

                HStack(spacing: 16) {
                    ForEach(actions(game, games)) { action in
                        Button(action: action.perform) {
                            Label(action.title, systemImage: action.systemImage)
                        }
                        .buttonStyle(FocusShelfActionStyle(isProminent: action.isProminent))
                        .focusEffectDisabled()
                        .disabled(!action.isEnabled)
                        .focused($focus, equals: .action(action.id))
                    }
                }
                .padding(.top, 10)
                .focusSection()
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let description = game.longDescription, !description.isEmpty {
                Text(description)
                    .font(.system(size: 22))
                    .lineSpacing(4)
                    .foregroundStyle(.white.opacity(0.68))
                    .lineLimit(4)
                    .frame(width: 500, alignment: .topLeading)
                    .padding(.top, 14)
            }
        }
        .id(game.id)
        .transition(.opacity.combined(with: .offset(y: 10)))
    }

    private func metaLine(for game: GameInfo) -> some View {
        HStack(spacing: 14) {
            if let badge = currentSection?.badge {
                HStack(spacing: 8) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 10, height: 10)
                        .shadow(color: .green, radius: 6)
                    Text(badge)
                        .foregroundStyle(Color.green)
                        .fontWeight(.semibold)
                }
            }
            ForEach(FocusShelfText.metadata(for: game), id: \.self) { item in
                Text(item)
            }
        }
        .font(.system(size: 24, weight: .medium))
        .foregroundStyle(.white.opacity(0.65))
    }

    // MARK: Shelf

    private var shelf: some View {
        Button {
            if let game = currentGame {
                onOpen(game, games)
            }
        } label: {
            FocusShelfCarousel(
                games: games,
                index: currentIndex,
                isFocused: focus == .shelf,
                accent: accent
            )
            .frame(maxWidth: .infinity)
            .frame(height: FocusShelfCarousel.height)
            .contentShape(Rectangle())
        }
        .buttonStyle(PassthroughButtonStyle())
        .focusEffectDisabled()
        .focused($focus, equals: .shelf)
        .onMoveCommand { direction in
            switch direction {
            case .left: move(by: -1)
            case .right: move(by: 1)
            default: break
            }
        }
        .handlesShelfControllerNavigation(
            isEnabled: focus == .shelf,
            onPrevious: { switchSection(by: -1) },
            onNext: { switchSection(by: 1) },
            onPreviousItem: { move(by: -1) },
            onNextItem: { move(by: 1) }
        )
        .accessibilityLabel(currentGame?.title ?? "")
        .accessibilityHint(currentSection?.title ?? "")
    }

    // MARK: Actions

    private func move(by offset: Int) {
        guard let section = currentSection, !games.isEmpty else { return }
        let next = min(max(currentIndex + offset, 0), games.count - 1)
        guard next != currentIndex else { return }
        withAnimation(slideAnimation) {
            selection[section.id] = games[next].id
        }
    }

    private func select(_ section: FocusShelfSection) {
        guard section.id != currentSection?.id else { return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) {
            sectionID = section.id
        }
    }

    private func switchSection(by offset: Int) {
        guard !sections.isEmpty,
              let index = sections.firstIndex(where: { $0.id == currentSection?.id })
        else { return }
        let next = (index + offset + sections.count) % sections.count
        select(sections[next])
    }

    private func updateAccent(for game: GameInfo?) async {
        let color = await ArtworkAccentColor.color(for: game?.boxArtUrl)
        guard !Task.isCancelled else { return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.8)) {
            accent = color ?? .white
        }
    }
}

extension FocusShelfScreen where Accessory == EmptyView {
    init(
        sections: [FocusShelfSection],
        emptyMessage: String,
        actions: @escaping (GameInfo, [GameInfo]) -> [FocusShelfAction],
        onOpen: @escaping (GameInfo, [GameInfo]) -> Void
    ) {
        self.init(
            sections: sections,
            emptyMessage: emptyMessage,
            actions: actions,
            onOpen: onOpen,
            accessory: { EmptyView() }
        )
    }
}

// MARK: - Text

@MainActor
enum FocusShelfText {
    /// Genre first, then each store once, e.g. ["Action", "Steam"].
    static func metadata(for game: GameInfo) -> [String] {
        var parts: [String] = []
        if let genre = game.genres?.first {
            parts.append(genre.capitalized)
        }
        var seenStores = Set<String>()
        for variant in game.variants {
            let name = variant.storeName
            if !name.isEmpty, seenStores.insert(name).inserted {
                parts.append(name)
            }
        }
        return Array(parts.prefix(3))
    }
}

// MARK: - Carousel

private struct FocusShelfCarousel: View {
    let games: [GameInfo]
    let index: Int
    let isFocused: Bool
    let accent: Color

    static let cardSize = CGSize(width: 236, height: 354)
    static let focusedScale: CGFloat = 1.22
    static let height: CGFloat = 470
    private static let spacing: CGFloat = 36
    private static let focusPush: CGFloat = 44
    private static let visibleRadius = 5

    private struct Placed: Identifiable {
        let game: GameInfo
        let distance: Int

        var id: String {
            game.id
        }
    }

    private var placed: [Placed] {
        guard !games.isEmpty else { return [] }
        let lower = max(0, index - Self.visibleRadius)
        let upper = min(games.count - 1, index + Self.visibleRadius)
        return (lower ... upper).map { Placed(game: games[$0], distance: $0 - index) }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            ForEach(placed) { item in
                let distance = item.distance
                let magnitude = abs(distance)
                FocusShelfCard(
                    game: item.game,
                    isCurrent: distance == 0,
                    isFocused: isFocused && distance == 0,
                    accent: accent
                )
                .frame(width: Self.cardSize.width, height: Self.cardSize.height)
                .scaleEffect(Self.scale(for: magnitude), anchor: .bottom)
                .brightness(distance == 0 ? 0 : -0.16 - 0.05 * Double(magnitude))
                .saturation(distance == 0 ? 1 : 0.85)
                .opacity(Self.opacity(for: magnitude))
                .offset(x: Self.offset(for: distance))
                .zIndex(Double(Self.visibleRadius - magnitude))
            }
        }
        .padding(.bottom, 34)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }

    private static func scale(for magnitude: Int) -> CGFloat {
        switch magnitude {
        case 0: focusedScale
        case 1: 0.94
        case 2: 0.86
        default: 0.8
        }
    }

    private static func opacity(for magnitude: Int) -> Double {
        switch magnitude {
        case 0, 1: 1
        case 2: 0.75
        case 3: 0.5
        case 4: 0.28
        default: 0
        }
    }

    private static func offset(for distance: Int) -> CGFloat {
        guard distance != 0 else { return 0 }
        let direction: CGFloat = distance > 0 ? 1 : -1
        return CGFloat(distance) * (cardSize.width + spacing) + direction * focusPush
    }
}

private struct FocusShelfCard: View {
    let game: GameInfo
    let isCurrent: Bool
    let isFocused: Bool
    let accent: Color

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 20, style: .continuous)
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Color.white.opacity(0.08)

            SharedArtworkImage(
                urlString: game.boxArtUrl,
                maxPixelSize: ArtworkImagePipeline.boxArtPixelSize
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()

            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.55),
                    .init(color: .black.opacity(0.78), location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 5) {
                Text(game.title)
                    .font(.system(size: 21, weight: .heavy))
                    .lineLimit(2)
                    .foregroundStyle(.white)
                if let detail = FocusShelfText.metadata(for: game).last {
                    Text(detail.uppercased())
                        .font(.system(size: 12, weight: .semibold))
                        .tracking(1.4)
                        .foregroundStyle(.white.opacity(0.68))
                        .lineLimit(1)
                }
            }
            .padding(16)
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(.white.opacity(isFocused ? 0.6 : 0), lineWidth: 2))
        // Calm glow: art-coloured, soft, stronger only while the shelf has focus.
        .shadow(color: accent.opacity(isCurrent ? (isFocused ? 0.42 : 0.22) : 0), radius: 46)
        .shadow(color: .black.opacity(0.45), radius: 22, y: 16)
        .background(alignment: .bottom) {
            Ellipse()
                .fill(accent.opacity(isCurrent ? 0.32 : 0))
                .frame(width: 300, height: 34)
                .blur(radius: 14)
                .offset(y: 28)
        }
        .animation(.easeOut(duration: 0.3), value: isFocused)
    }
}

// MARK: - Backdrop

private struct FocusShelfBackdrop: View {
    let game: GameInfo?
    let accent: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Color(red: 0.027, green: 0.031, blue: 0.047)

            if let game {
                SharedArtworkImage(
                    urlString: game.heroImageUrl ?? game.heroBannerUrl ?? game.boxArtUrl,
                    maxPixelSize: 320
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .scaleEffect(1.3)
                .blur(radius: 80)
                .saturation(1.3)
                .opacity(0.6)
                .id(game.id)
                .transition(.opacity)
            }

            RadialGradient(
                colors: [accent.opacity(0.3), .clear],
                center: UnitPoint(x: 0.75, y: 0.2),
                startRadius: 0,
                endRadius: 900
            )

            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.5), location: 0),
                    .init(color: .clear, location: 0.28),
                    .init(color: .clear, location: 0.5),
                    .init(color: .black.opacity(0.8), location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .clipped()
        .animation(reduceMotion ? nil : .easeInOut(duration: 1.0), value: game?.id)
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Controls

private struct FocusShelfTabLabel: View {
    let title: String
    let count: Int
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.system(size: 24, weight: .semibold))
            Text(verbatim: "\(count)")
                .font(.system(size: 16, weight: .semibold))
                .monospacedDigit()
                .padding(.horizontal, 10)
                .padding(.vertical, 2)
                .background(.white.opacity(0.16), in: Capsule())
        }
        .foregroundStyle(.white.opacity(isSelected ? 1 : 0.6))
        .overlay(alignment: .bottom) {
            Capsule()
                .fill(.white)
                .frame(height: 3)
                .shadow(color: .white.opacity(0.7), radius: 8)
                .offset(y: 12)
                .opacity(isSelected ? 1 : 0)
        }
    }
}

private struct FocusShelfTabStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        FocusShelfTabBody(configuration: configuration)
    }

    private struct FocusShelfTabBody: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            configuration.label
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
                .background(Capsule().fill(.white.opacity(isFocused ? 0.2 : 0)))
                .scaleEffect(isFocused ? 1.06 : 1)
                .animation(.easeOut(duration: 0.18), value: isFocused)
        }
    }
}

private struct FocusShelfActionStyle: ButtonStyle {
    let isProminent: Bool

    func makeBody(configuration: Configuration) -> some View {
        FocusShelfActionBody(configuration: configuration, isProminent: isProminent)
    }

    private struct FocusShelfActionBody: View {
        let configuration: ButtonStyleConfiguration
        let isProminent: Bool
        @Environment(\.isFocused) private var isFocused
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            let filled = isProminent || isFocused
            configuration.label
                .font(.system(size: 24, weight: .bold))
                .padding(.horizontal, 34)
                .padding(.vertical, 14)
                .foregroundStyle(filled ? Color.black : Color.white)
                .background(
                    Capsule().fill(filled ? Color.white : Color.white.opacity(0.16))
                )
                .overlay(Capsule().strokeBorder(.white.opacity(filled ? 0 : 0.18), lineWidth: 1))
                .opacity(isEnabled ? 1 : 0.45)
                .scaleEffect(isFocused ? 1.08 : (configuration.isPressed ? 0.97 : 1))
                .shadow(color: .white.opacity(isFocused ? 0.3 : 0), radius: 20)
                .animation(.easeOut(duration: 0.18), value: isFocused)
        }
    }
}

// MARK: - Art colour

/// Average colour of a game's box art, nudged to a usable glow tint and cached per URL.
@MainActor
enum ArtworkAccentColor {
    private static var cache: [String: Color] = [:]

    static func color(for urlString: String?) async -> Color? {
        guard let urlString, let url = URL(string: urlString) else { return nil }
        if let cached = cache[urlString] {
            return cached
        }
        guard let image = try? await ArtworkImagePipeline.shared.image(
            for: url,
            maxPixelSize: ArtworkImagePipeline.boxArtPixelSize
        ),
            let color = averageColor(of: image)
        else { return nil }
        cache[urlString] = color
        return color
    }

    nonisolated static func averageColor(of image: CGImage) -> Color? {
        var pixel: [UInt8] = [0, 0, 0, 0]
        let drawn = pixel.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: 1,
                height: 1,
                bitsPerComponent: 8,
                bytesPerRow: 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            return true
        }
        guard drawn else { return nil }
        let average = UIColor(
            red: CGFloat(pixel[0]) / 255,
            green: CGFloat(pixel[1]) / 255,
            blue: CGFloat(pixel[2]) / 255,
            alpha: 1
        )
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        var alpha: CGFloat = 0
        average.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
        return Color(hue: Double(hue), saturation: Double(max(saturation, 0.45)), brightness: 0.95)
    }
}
