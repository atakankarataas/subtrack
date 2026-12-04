import SwiftUI

/// The square mark shown next to every subscription.
///
/// Shows the service's real app icon when one can be found (see
/// `BrandIconService`), and otherwise — or until it has loaded — a tile drawn
/// locally from `BrandCatalog`, so there is never an empty square.
struct BrandMarkView: View {
    let name: String
    var size: CGFloat = 44

    @AppStorage(BrandIconService.enabledDefaultsKey) private var fetchesIcons = true
    @State private var remoteIcon: UIImage?
    @State private var loadedKey: String?

    private var request: BrandIconRequest {
        BrandIconRequest(name: name)
    }

    private var mark: BrandMark {
        BrandCatalog.mark(for: name)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: size * 0.235, style: .continuous)
    }

    /// Prefer the memory cache so rows that scroll back in show the real icon
    /// on their first frame instead of flashing the fallback tile.
    private var icon: UIImage? {
        guard fetchesIcons else { return nil }
        if loadedKey == request.key, let remoteIcon { return remoteIcon }
        return BrandIconService.cachedImage(for: request)
    }

    var body: some View {
        Group {
            if let icon {
                // App Store artwork often carries a white rim or white
                // corners. Scale it slightly past the mask so they are cut
                // off, and draw no white backing that could show through.
                Image(uiImage: icon)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fill)
                    .frame(width: size, height: size)
                    .scaleEffect(1.1)
                    .clipShape(shape)
                    .overlay {
                        shape.strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
                    }
                    .transition(.opacity)
            } else {
                localTile
                    .transition(.opacity)
            }
        }
        .frame(width: size, height: size)
        .animation(.easeOut(duration: 0.2), value: icon != nil)
        .task(id: fetchesIcons ? request.key : "") {
            await loadIcon()
        }
        .accessibilityHidden(true)
    }

    private func loadIcon() async {
        let request = request
        guard fetchesIcons, request.isEligible else {
            remoteIcon = nil
            loadedKey = nil
            return
        }

        if BrandIconService.cachedImage(for: request) != nil { return }

        // The add screen re-renders on every keystroke; wait until typing
        // pauses so "S", "Sp", "Spo"… do not each hit the network.
        // `.task(id:)` cancels this sleep when the name changes again.
        try? await Task.sleep(for: .milliseconds(450))
        guard !Task.isCancelled else { return }

        let image = await BrandIconService.shared.icon(for: request)
        guard !Task.isCancelled else { return }

        remoteIcon = image
        loadedKey = request.key
    }

    private var localTile: some View {
        shape
            .fill(mark.gradient)
            .overlay {
                // Soft top highlight keeps the tile from looking flat.
                shape
                    .fill(
                        LinearGradient(
                            colors: [.white.opacity(0.28), .clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
            }
            .overlay { glyph }
            .overlay {
                shape.strokeBorder(.white.opacity(0.16), lineWidth: max(size * 0.018, 0.5))
            }
            .frame(width: size, height: size)
    }

    @ViewBuilder
    private var glyph: some View {
        if let symbol = mark.symbol {
            Image(systemName: symbol)
                .font(.system(size: size * 0.44, weight: .semibold))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.18), radius: size * 0.04, y: size * 0.02)
        } else {
            Text(mark.monogram)
                .font(.system(size: size * (mark.monogram.count > 1 ? 0.36 : 0.46), weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.18), radius: size * 0.04, y: size * 0.02)
        }
    }
}

#Preview {
    ScrollView {
        LazyVGrid(columns: Array(repeating: GridItem(), count: 4), spacing: 18) {
            ForEach(
                BrandCatalog.popularNames + ["Spor Salonu", "Kira", "My Newsletter", "Zeynep's Gym"],
                id: \.self
            ) { name in
                VStack(spacing: 8) {
                    BrandMarkView(name: name, size: 54)

                    Text(name)
                        .font(.caption2)
                        .multilineTextAlignment(.center)
                }
            }
        }
        .padding()
    }
}
