#if DEBUG
    import UIKit

    /// Sample games with generated box art, used only by simulator design screenshots
    /// (`--cloudnow-ui-design-gallery`). The art is drawn locally, so no network is needed.
    enum DesignGalleryFixtures {
        private struct Spec {
            let id: String
            let title: String
            let genre: String
            let store: String
            let description: String
            let hues: (Double, Double)
        }

        private static let specs: [Spec] = [
            Spec(id: "gallery-ashfall", title: "Ashfall Meridian", genre: "ACTION", store: "STEAM",
                 description: "A scorched frontier, a failing sun and a map that redraws itself every night.", hues: (14, 338)),
            Spec(id: "gallery-neon", title: "Neon Harbor", genre: "RACING", store: "EPIC_GAMES_STORE",
                 description: "Night races through a flooded megacity. Wet asphalt, loud engines, no speed limits.", hues: (186, 292)),
            Spec(id: "gallery-hollow", title: "Hollow Crown", genre: "RPG", store: "STEAM",
                 description: "Climb a dead king's tower one broken throne room at a time.", hues: (268, 330)),
            Spec(id: "gallery-velvet", title: "Velvet Circuit", genre: "FIGHTING", store: "XBOX",
                 description: "Eight fighters, one arena and a crowd that votes on the rules.", hues: (326, 36)),
            Spec(id: "gallery-tide", title: "Tidebreaker", genre: "SURVIVAL", store: "STEAM",
                 description: "Build a raft, outlast the storm season and learn what lives below.", hues: (196, 150)),
            Spec(id: "gallery-lantern", title: "Last Lantern", genre: "ADVENTURE", store: "XBOX",
                 description: "A quiet journey across a world that went dark. You carry the only light.", hues: (42, 8)),
            Spec(id: "gallery-starward", title: "Starward Drift", genre: "SIMULATION", store: "EPIC_GAMES_STORE",
                 description: "Trade, salvage and smuggle between stations that rarely agree on anything.", hues: (232, 190)),
            Spec(id: "gallery-ironbloom", title: "Ironbloom", genre: "STRATEGY", store: "STEAM",
                 description: "Grow a city from a single seed vault before the rust spreads.", hues: (120, 56)),
            Spec(id: "gallery-tigers", title: "Paper Tigers", genre: "PARTY", store: "XBOX",
                 description: "Four players, one folding fortress and a very large cat.", hues: (28, 300)),
            Spec(id: "gallery-obsidian", title: "Obsidian Run", genre: "ROGUELIKE", store: "STEAM",
                 description: "Every descent rewrites the dungeon. Every death teaches it something.", hues: (280, 220)),
        ]

        static let favoriteIDs: Set<String> = ["gallery-ashfall", "gallery-neon", "gallery-velvet", "gallery-lantern"]
        static let recentIDs = ["gallery-neon", "gallery-ashfall", "gallery-tide", "gallery-obsidian"]

        static func games() -> [GameInfo] {
            specs.map { spec in
                let art = artURL(for: spec)
                return GameInfo(
                    id: spec.id,
                    title: spec.title,
                    longDescription: spec.description,
                    genres: [spec.genre],
                    developer: "BeezlesCloud",
                    publisher: "BeezlesCloud",
                    contentRating: "Everyone",
                    boxArtUrl: art,
                    heroBannerUrl: nil,
                    heroImageUrl: art,
                    supportedFeatures: [],
                    screenshots: [],
                    isInLibrary: true,
                    variants: [
                        GameVariant(
                            id: "\(spec.id)-variant",
                            appStore: spec.store,
                            appId: "\(spec.id)-app",
                            isOwned: true
                        ),
                    ]
                )
            }
        }

        private static func artURL(for spec: Spec) -> String? {
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("design-gallery-\(spec.id).png")
            if !FileManager.default.fileExists(atPath: url.path) {
                guard let data = renderArt(for: spec) else { return nil }
                try? data.write(to: url)
            }
            return url.absoluteString
        }

        private static func renderArt(for spec: Spec) -> Data? {
            let size = CGSize(width: 480, height: 720)
            let renderer = UIGraphicsImageRenderer(size: size)
            let image = renderer.image { context in
                let cg = context.cgContext
                let top = UIColor(hue: spec.hues.0 / 360, saturation: 0.85, brightness: 0.78, alpha: 1)
                let bottom = UIColor(hue: spec.hues.1 / 360, saturation: 0.75, brightness: 0.24, alpha: 1)
                if let gradient = CGGradient(
                    colorsSpace: CGColorSpaceCreateDeviceRGB(),
                    colors: [top.cgColor, bottom.cgColor] as CFArray,
                    locations: [0, 1]
                ) {
                    cg.drawLinearGradient(
                        gradient,
                        start: .zero,
                        end: CGPoint(x: size.width, y: size.height),
                        options: []
                    )
                }
                UIColor(hue: (spec.hues.0 + 20) / 360, saturation: 0.9, brightness: 1, alpha: 0.85).setFill()
                cg.fillEllipse(in: CGRect(x: 110, y: 200, width: 260, height: 260))
                UIColor(white: 0, alpha: 0.35).setFill()
                cg.fill(CGRect(x: 0, y: 500, width: size.width, height: 220))
                let attributes: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 50, weight: .heavy),
                    .foregroundColor: UIColor.white,
                ]
                NSString(string: spec.title.uppercased()).draw(
                    in: CGRect(x: 32, y: 40, width: size.width - 64, height: 140),
                    withAttributes: attributes
                )
            }
            return image.pngData()
        }
    }
#endif
