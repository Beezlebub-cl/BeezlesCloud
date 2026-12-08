import SwiftUI

enum LibrarySortOrder: String, CaseIterable {
    case `default` = "Default"
    case titleAZ = "A → Z"
    case titleZA = "Z → A"
    case recentFirst = "Recently Played"

    var label: String {
        L10n.librarySortLabel(self)
    }
}

struct LibraryView: View {
    let onPlay: (GameInfo) -> Void

    @Environment(AuthManager.self) var authManager
    @Environment(GamesViewModel.self) var viewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var carouselRequest: CarouselRequest?
    @State private var carouselRestoreFocusID: String?
    @State private var expandedGame: GameInfo?
    @AppStorage("libraryUsesGridLayout") private var usesGridLayout = false
    @FocusState private var focusedGameId: String?
    private let columns = [
        GridItem(.adaptive(minimum: 220, maximum: 260), spacing: 40),
    ]

    /// The calm shelf is shown unless the grid was chosen or a search or filter is active.
    private var showsShelf: Bool {
        !usesGridLayout
            && viewModel.librarySearchText.isEmpty
            && viewModel.libraryFilterState.isEmpty
            && !viewModel.libraryGames.isEmpty
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        // The tvOS search field opens an inline keyboard at the top of the screen. The grid
        // scrolls it away; the shelf does not scroll, so the field would trap focus above it.
        if showsShelf {
            libraryScreen
        } else {
            libraryScreen
                .searchable(
                    text: $viewModel.librarySearchText,
                    prompt: viewModel.libraryGames.isEmpty
                        ? Text(L10n.text("loading_library"))
                        : Text(L10n.format("search_games_count", viewModel.libraryGames.count))
                )
        }
    }

    private var libraryScreen: some View {
        @Bindable var viewModel = viewModel

        return ZStack {
            if viewModel.libraryGames.isEmpty, viewModel.isLibraryLoading {
                CloudCatalogLoadingGrid()
            } else if viewModel.libraryGames.isEmpty {
                emptyState
            } else {
                gameContent
            }
        }
        .fullScreenCover(
            item: $carouselRequest,
            onDismiss: restoreCarouselFocus
        ) { req in
            GameCarouselView(request: req, onPlay: onPlay, onDismiss: { lastId in
                carouselRestoreFocusID = lastId
                carouselRequest = nil
            })
            .environment(viewModel)
        }
        .fullScreenCover(item: $expandedGame) { game in
            GameDetailView(game: game, onPlay: { g in
                expandedGame = nil
                onPlay(g)
            })
            .environment(viewModel)
            .blocksGlobalControllerNavigation()
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: carouselRequest?.id)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    if usesGridLayout {
                        // The shelf has no search or filter controls, so start it unfiltered.
                        viewModel.librarySearchText = ""
                        viewModel.libraryFilterState.clear()
                    }
                    usesGridLayout.toggle()
                } label: {
                    Label(
                        usesGridLayout ? "Shelf view" : "Grid view",
                        systemImage: usesGridLayout ? "rectangle.split.3x1" : "square.grid.3x3"
                    )
                }
                .accessibilityIdentifier("libraryLayoutToggleButton")

                Button {
                    Task { await viewModel.refreshLibrary(authManager: authManager) }
                } label: {
                    Label(L10n.text("reload_from_geforce_now"), systemImage: "arrow.clockwise")
                }
                .disabled(viewModel.isLibraryLoading || viewModel.isFullLibraryRefreshRunning)
                .accessibilityIdentifier("reloadLibraryFromGeForceNowButton")
            }
        }
    }

    private func restoreCarouselFocus() {
        guard let carouselRestoreFocusID else { return }
        self.carouselRestoreFocusID = nil
        Task { @MainActor in
            await Task.yield()
            try? await Task.sleep(for: .milliseconds(150))
            guard carouselRequest == nil else { return }
            focusedGameId = nil
            await Task.yield()
            focusedGameId = carouselRestoreFocusID
        }
    }

    /// The calm shelf is the default; searching, filtering, or choosing grid view shows the grid.
    @ViewBuilder
    private var gameContent: some View {
        let visibleGames = viewModel.filteredLibraryGames

        if !showsShelf {
            gameGrid(visibleGames)
        } else {
            FocusShelfScreen(
                sections: shelfSections(visibleGames),
                emptyMessage: L10n.text("library_empty"),
                actions: { game, games in shelfActions(for: game, in: games) },
                onOpen: { game, games in
                    carouselRequest = CarouselRequest(games: games, startId: game.id)
                }
            )
        }
    }

    private func shelfSections(_ games: [GameInfo]) -> [FocusShelfSection] {
        let byID = Dictionary(games.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var sections = [FocusShelfSection(id: "all", title: L10n.text("all"), games: games)]
        let favorites = games.filter { viewModel.favoriteIds.contains($0.id) }
        if !favorites.isEmpty {
            sections.append(FocusShelfSection(id: "favorites", title: L10n.text("favorites"), games: favorites))
        }
        let recent = viewModel.recentlyPlayedIds.compactMap { byID[$0] }
        if !recent.isEmpty {
            sections.append(FocusShelfSection(id: "recent", title: L10n.text("recently_played"), games: recent))
        }
        return sections
    }

    private func shelfActions(for game: GameInfo, in games: [GameInfo]) -> [FocusShelfAction] {
        let isFavorite = viewModel.favoriteIds.contains(game.id)
        return [
            FocusShelfAction(id: "play", title: L10n.text("play"), systemImage: "play.fill", isProminent: true) {
                onPlay(game)
            },
            FocusShelfAction(id: "details", title: L10n.text("details"), systemImage: "info.circle") {
                carouselRequest = CarouselRequest(games: games, startId: game.id)
            },
            FocusShelfAction(
                id: "favorite",
                title: L10n.text(isFavorite ? "remove_from_favorites" : "add_to_favorites"),
                systemImage: isFavorite ? "star.fill" : "star"
            ) {
                viewModel.toggleFavorite(game.id)
            },
        ]
    }

    private func gameGrid(_ visibleGames: [GameInfo]) -> some View {
        @Bindable var viewModel = viewModel

        return GameGrid(
            games: visibleGames,
            focusedId: $focusedGameId,
            hasActiveFilters: !viewModel.libraryFilterState.isEmpty,
            onClearFilters: { viewModel.libraryFilterState.clear() },
            onSelect: { game in
                carouselRequest = CarouselRequest(games: visibleGames, startId: game.id)
            },
            onExpand: { game in
                expandedGame = game
            },
            header: {
                filterHeader(visibleGames: visibleGames)
            }
        )
    }

    private func filterHeader(visibleGames: [GameInfo]) -> some View {
        @Bindable var viewModel = viewModel

        return VStack(alignment: .leading, spacing: 0) {
            if let statusMessage = viewModel.libraryError ?? viewModel.libraryWarning {
                HStack(spacing: 12) {
                    Image(systemName: "exclamationmark.triangle.fill")
                    Text(statusMessage)
                        .font(.caption)
                        .lineLimit(2)
                }
                .foregroundStyle(viewModel.libraryError == nil ? .orange : .red)
                .padding(.horizontal, 60)
                .padding(.top, 24)
            }
            GameFilterBar(
                totalCount: viewModel.libraryGames.count,
                resultCount: visibleGames.count,
                context: .library,
                options: viewModel.libraryFilterOptions,
                availableSortOrders: LibrarySortOrder.allCases,
                previewBaseCount: viewModel.libraryFilterBaseCount,
                previewCount: viewModel.libraryPreviewCount,
                filterState: $viewModel.libraryFilterState,
                sortOrder: $viewModel.librarySortOrder
            )
        }
    }

    private var emptyState: some View {
        VStack(spacing: 24) {
            Image(systemName: viewModel.libraryError != nil ? "exclamationmark.triangle" : "books.vertical")
                .font(.system(size: 60))
                .foregroundStyle(.secondary)
            Text(viewModel.libraryError != nil ? L10n.text("library_failed_to_load") : L10n.text("library_empty"))
                .font(.title2.weight(.semibold))
                .foregroundStyle(.primary)
            if let err = viewModel.libraryError ?? viewModel.error {
                Text(err)
                    .font(.caption)
                    .foregroundStyle(.red.opacity(0.8))
                    .multilineTextAlignment(.center)
            } else {
                Text(L10n.text("games_you_own_or_have_linked_will_appear_here"))
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(60)
    }
}

// MARK: - Shared Game Views

struct GameBoxArt: View {
    let url: String?

    var body: some View {
        SharedArtworkImage(
            urlString: url,
            maxPixelSize: ArtworkImagePipeline.boxArtPixelSize
        )
        .aspectRatio(2 / 3, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

struct GameCardLabel: View {
    let game: GameInfo
    var showLibraryBadge: Bool = false

    var body: some View {
        CloudCatalogCardLabel(
            title: game.title,
            artworkURL: game.boxArtUrl,
            heroArtworkURL: game.heroImageUrl ?? game.heroBannerUrl,
            badge: showLibraryBadge && game.isInLibrary
                ? CloudCatalogCardBadge(
                    title: L10n.text("in_library"),
                    systemImage: nil,
                    foregroundColor: .black,
                    backgroundColor: .green.opacity(0.85),
                    isProminent: true
                )
                : nil,
            focusedFooter: focusedFooter
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(game.title)
        .accessibilityValue(accessibilityDetails)
    }

    var focusedFooter: CloudCatalogCardFooter? {
        let stores = storeNames
        let subscriptions = game.subscriptions.map(\.label)
        guard !stores.isEmpty || !subscriptions.isEmpty || game.isInstallToPlay else { return nil }
        return CloudCatalogCardFooter(
            stores: stores,
            subscriptions: subscriptions,
            isInstallToPlay: game.isInstallToPlay
        )
    }

    private var storeNames: [String] {
        var seenStores = Set<String>()
        return game.variants.compactMap { variant in
            let code = GameStoreFilter.normalizedCode(variant.appStore)
            guard GameStoreFilter.isDisplayable(code), seenStores.insert(code).inserted else {
                return nil
            }
            return L10n.storeName(for: code)
        }
    }

    private var accessibilityDetails: String {
        var details: [String] = []
        if showLibraryBadge, game.isInLibrary {
            details.append(L10n.text("in_library"))
        }
        if !storeNames.isEmpty {
            details.append(storeNames.joined(separator: ", "))
        }
        if !game.subscriptions.isEmpty {
            details.append(L10n.format(
                "available_with_subscription",
                game.subscriptions.map(\.label).joined(separator: ", ")
            ))
        }
        if game.isInstallToPlay {
            details.append(L10n.text("install_to_play"))
        }
        return details.joined(separator: ". ")
    }
}

// MARK: - Shared Game Grid

struct GameGrid<Header: View>: View {
    let games: [GameInfo]
    var focusedId: FocusState<String?>.Binding
    var showLibraryBadge: Bool = false
    var pageSize: Int?
    var boxArtPrefetchDistance = 0
    let hasActiveFilters: Bool
    let onClearFilters: () -> Void
    let onSelect: (GameInfo) -> Void
    let onExpand: (GameInfo) -> Void // Nouveau closure pour l'expansion directe
    @ViewBuilder let header: Header

    @Environment(GamesViewModel.self) var viewModel

    var body: some View {
        CloudCatalogGrid(
            items: games,
            focusedId: focusedId,
            pageSize: pageSize,
            loadMoreDistance: boxArtPrefetchDistance,
            hasActiveFilters: hasActiveFilters,
            onClearFilters: onClearFilters,
            onSelect: onSelect,
            onItemVisible: { _, index in gameAppeared(at: index) },
            header: { header },
            cardLabel: { game in
                GameCardLabel(game: game, showLibraryBadge: showLibraryBadge)
            },
            menuContent: { game in
                Button {
                    onExpand(game)
                } label: {
                    Label("Info", systemImage: "info.circle")
                }
                if game.isInLibrary {
                    let isFav = viewModel.favoriteIds.contains(game.id)
                    Button { viewModel.toggleFavorite(game.id) } label: {
                        Label(
                            isFav ? "Remove from Favorites" : "Add to Favorites",
                            systemImage: isFav ? "star.slash.fill" : "star"
                        )
                    }
                    if game.variants.count > 1 {
                        Menu("Launch via...") {
                            ForEach(game.variants, id: \.id) { variant in
                                Button {
                                    viewModel.setPreferredStore(gameId: game.id, variantId: variant.id)
                                } label: {
                                    if viewModel.preferredVariantId(for: game) == variant.id {
                                        Label(variant.storeName, systemImage: "checkmark")
                                    } else {
                                        Text(variant.storeName)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        )
    }

    private func gameAppeared(at index: Int) {
        guard boxArtPrefetchDistance > 0 else { return }
        let start = index + 1
        let end = min(games.count, start + boxArtPrefetchDistance)
        if start < end {
            BoxArtPrefetcher.shared.prefetch(
                games[start ..< end].compactMap(\.boxArtUrl)
            )
        }
    }
}

struct GameCardView: View {
    let game: GameInfo
    let onPlay: () -> Void

    var body: some View {
        Button(action: onPlay) {
            GameCardLabel(game: game)
        }
        .buttonStyle(.card)
    }
}
