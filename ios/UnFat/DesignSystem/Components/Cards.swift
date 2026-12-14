import SwiftUI

/// Bold-style surfaces for the redesign: elevated cards, a coral hero fill and stat tiles.
extension Palette {
    /// Graphite hero fill (charcoal to near black); text on it is white, controls on it use the accent.
    static var heroFill: LinearGradient {
        LinearGradient(
            colors: [Color(red: 0.23, green: 0.23, blue: 0.25), Color(red: 0.09, green: 0.09, blue: 0.10)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

extension View {
    /// Rounded elevated card on the grouped background.
    func cardSurface(padding: CGFloat = Spacing.md) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.secondaryGroupedBackground, in: .rect(cornerRadius: Radius.card, style: .continuous))
            .shadow(color: .black.opacity(0.06), radius: 8, y: 2)
    }

    /// Hero card filled with the coral gradient.
    func heroSurface(padding: CGFloat = Spacing.md) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(Palette.onAccent)
            .background(Palette.heroFill, in: .rect(cornerRadius: Radius.card, style: .continuous))
            // Warm glow in one corner and a hairline highlight give the graphite some depth.
            .background(alignment: .topTrailing) {
                RadialGradient(colors: [Palette.accent.opacity(0.22), .clear], center: .topTrailing, startRadius: 0, endRadius: 220)
                    .clipShape(.rect(cornerRadius: Radius.card, style: .continuous))
            }
            .overlay {
                RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                    .strokeBorder(LinearGradient(colors: [.white.opacity(0.14), .white.opacity(0.02)], startPoint: .top, endPoint: .bottom), lineWidth: 1)
            }
            // Extent (radius + y) must fit the 8 pt list-row inset, or the row clips it into a visible halo.
            .shadow(color: .black.opacity(0.2), radius: 6, y: 2)
    }
}

/// Big number with a small caption, used in stat rows.
struct StatTile: View {
    let value: String
    let caption: LocalizedStringKey
    var systemImage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Palette.accent)
                    .frame(width: 30, height: 30)
                    .background(Palette.accent.opacity(0.14), in: .circle)
                    .padding(.bottom, Spacing.xxs)
            }
            Text(verbatim: value)
                .font(.system(.title, design: .rounded, weight: .bold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(caption)
                .font(.footnote)
                .foregroundStyle(Palette.secondaryLabel)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface(padding: Spacing.sm)
    }
}

/// Section title in the card layouts.
struct CardSectionTitle: View {
    let title: LocalizedStringKey

    init(_ title: LocalizedStringKey) { self.title = title }

    var body: some View {
        Text(title)
            .font(.title3.weight(.semibold))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, Spacing.xs)
    }
}
