import SwiftUI

/// Calm focus shelf for the library: a single row of box art with the focused game's
/// artwork blurred behind it and its title and actions above.
///
/// Cards use the system card button style, so focus lift, tilt, and the specular highlight
/// come from tvOS itself. The shelf only adds the backdrop crossfade, neighbour dimming,
/// and centring of the focused card.
struct CalmLibraryShelf: View {
    let games: [GameInfo]
    let onPlay: (GameInfo) -> Void
    let onSelect: (GameInfo) -> Void

    @Environment(GamesViewModel.self) private var viewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shelf: Shelf = .all
    @State private var currentID: String?
    @FocusState private var focusedID: String?

    enum Shelf: CaseIterable, Identifiable {
        case all
        case favorites
        case recent

        var id: Self {
            self
        }

        var title: String {
            switch self {
            case .all: L10n.text("all")
            case .favorites: L10n.text("favorites")
            case .recent: L10n.text("recently_played")
            }
        }
    }

    private static let backdropPixelSize = 320
    private static let cardSize = CGSize(width: 240, height: 360)

    var body: some View {
        let items = games(in: shelf)
        let current = items.first { $0.id == currentID } ?? items.first

        ZStack(alignment: .topLeading) {
            backdrop(for: current)

            VStack(alignment: .leading, spacing: 32) {
                shelfPicker

                if let current {
                    details(for: current)
                }

                Spacer(minLength: 0)

                if items.isEmpty {
                    Text(L10n.text("library_empty"))
                        .font(.title3)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: Self.cardSize.height, alignment: .center)
                } else {
                    shelfRow(items)
                }
            }
            .padding(.horizontal, 80)
            .padding(.top, 20)
            .padding(.bottom, 30)
        }
        .onChange(of: shelf) { _, newShelf in
            currentID = games(in: newShelf).first?.id
        }
    }

    // MARK: Data

    private func games(in shelf: Shelf) -> [GameInfo] {
        switch shelf {
        case .all:
            return games
        case .favorites:
            return games.filter { viewModel.favoriteIds.contains($0.id) }
        case .recent:
            let byID = Dictionary(games.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            return viewModel.recentlyPlayedIds.compactMap { byID[$0] }
        }
    }

    private func metadata(for game: GameInfo) -> String {
        var parts: [String] = []
        if let genre = game.genres?.first {
            parts.append(genre)
        }
        var seenStores = Set<String>()
        for variant in game.variants {
            let name = variant.storeName
            if !name.isEmpty, seenStores.insert(name).inserted {
                parts.append(name)
            }
        }
        return parts.prefix(4).joined(separator: " · ")
    }

    // MARK: Sections

    private func backdrop(for game: GameInfo?) -> some View {
        ZStack {
            Color.black

            if let game {
                SharedArtworkImage(
                    urlString: game.heroBannerUrl ?? game.heroImageUrl ?? game.boxArtUrl,
                    maxPixelSize: Self.backdropPixelSize
                )
                .scaleEffect(1.2)
                .blur(radius: 70)
                .saturation(1.15)
                .opacity(0.55)
                .id(game.id)
                .transition(.opacity)
            }

            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.55), location: 0),
                    .init(color: .clear, location: 0.3),
                    .init(color: .clear, location: 0.55),
                    .init(color: .black.opacity(0.8), location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.9), value: game?.id)
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var shelfPicker: some View {
        Picker(selection: $shelf) {
            ForEach(Shelf.allCases) { option in
                Text(verbatim: "\(option.title)  \(games(in: option).count)")
                    .tag(option)
            }
        } label: {
            EmptyView()
        }
        .pickerStyle(.segmented)
        .frame(maxWidth: 760)
        .focusSection()
    }

    private func details(for game: GameInfo) -> some View {
        let meta = metadata(for: game)

        return VStack(alignment: .leading, spacing: 18) {
            Text(game.title)
                .font(.system(size: 76, weight: .bold))
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .shadow(color: .black.opacity(0.4), radius: 20, y: 6)

            if !meta.isEmpty {
                Text(meta)
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 24) {
                Button {
                    onPlay(game)
                } label: {
                    Label(L10n.text("play"), systemImage: "play.fill")
                }

                Button {
                    onSelect(game)
                } label: {
                    Label(L10n.text("details"), systemImage: "info.circle")
                }
            }
            .focusSection()
        }
        .frame(maxWidth: 1100, alignment: .leading)
        .id(game.id)
        .transition(.opacity)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: game.id)
    }

    private func shelfRow(_ items: [GameInfo]) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                LazyHStack(spacing: 48) {
                    ForEach(items, id: \.id) { game in
                        CalmShelfCard(
                            game: game,
                            size: Self.cardSize,
                            isFocused: focusedID == game.id,
                            action: { onSelect(game) }
                        )
                        .focused($focusedID, equals: game.id)
                        .id(game.id)
                    }
                }
                .padding(.vertical, 40)
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            .onChange(of: focusedID) { _, id in
                guard let id else { return }
                currentID = id
                withAnimation(reduceMotion ? nil : .smooth(duration: 0.5)) {
                    proxy.scrollTo(id, anchor: .center)
                }
            }
        }
        .defaultFocus($focusedID, currentID ?? items.first?.id)
        .focusSection()
    }
}

// MARK: - Card

private struct CalmShelfCard: View {
    let game: GameInfo
    let size: CGSize
    let isFocused: Bool
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            SharedArtworkImage(
                urlString: game.boxArtUrl,
                maxPixelSize: ArtworkImagePipeline.boxArtPixelSize
            )
            .frame(width: size.width, height: size.height)
            .clipped()
        }
        .buttonStyle(.card)
        // Calm level: a soft white halo on focus, no colour glow.
        .shadow(color: .white.opacity(isFocused ? 0.16 : 0), radius: 40)
        .opacity(isFocused ? 1 : 0.7)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: isFocused)
        .accessibilityLabel(game.title)
    }
}
