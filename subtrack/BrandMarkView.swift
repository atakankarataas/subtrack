import SwiftUI

/// The square mark shown next to every subscription.
///
/// Drawn locally from `BrandCatalog`, so it is sharp at any size, needs no
/// network round-trip, never flickers in and never leaks the list of services
/// somebody subscribes to.
struct BrandMarkView: View {
    let name: String
    var size: CGFloat = 44

    private var mark: BrandMark {
        BrandCatalog.mark(for: name)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
    }

    var body: some View {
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
            .shadow(color: mark.tint.opacity(0.32), radius: size * 0.14, y: size * 0.07)
            .accessibilityHidden(true)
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
