import SwiftUI

struct ArtImage: View {
    let name: String
    var body: some View {
        Image(name)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
    }
}

struct RoomBackdrop: View {
    let imageName: String
    var body: some View {
        GeometryReader { geo in
            Image(imageName)
                .resizable()
                .scaledToFill()
                .frame(width: geo.size.width, height: geo.size.height)
                .clipped()
        }
        .ignoresSafeArea()
    }
}

struct PrimaryArtButton: View {
    let title: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                ArtImage(name: "ui_button_primary_blank")
                Text(title)
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.35), radius: 1, y: 1)
                    .offset(x: 28)
            }
            .frame(height: 78)
        }
        .buttonStyle(SpringPressStyle())
    }
}

struct KitButton: View {
    let title: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                ArtImage(name: "ui_button_primary_blank")
                Text(title)
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.35), radius: 1, y: 1)
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                    .padding(.leading, 36)
                    .padding(.trailing, 10)
            }
        }
        .buttonStyle(SpringPressStyle())
    }
}

/// Styled action button with no gift icon, for tutorial and panel confirmations.
struct PlainKitButton: View {
    let title: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.35), radius: 1, y: 1)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .padding(.horizontal, 18)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.33, green: 0.68, blue: 0.98),
                                    Color(red: 0.12, green: 0.42, blue: 0.90)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(Color.white.opacity(0.55), lineWidth: 2)
                        }
                        .shadow(color: .black.opacity(0.28), radius: 3, y: 2)
                }
        }
        .buttonStyle(SpringPressStyle())
    }
}

struct SpringPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.62), value: configuration.isPressed)
    }
}

struct CoinPill: View {
    let coins: Int

    var body: some View {
        ZStack {
            ArtImage(name: "ui_coin_pill")
                .frame(width: 132, height: 46)
            Text(coins.formatted())
                .font(.system(size: 15, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.35), radius: 1, y: 1)
                .frame(width: 62)
                .offset(x: 4)
        }
    }
}

struct StarRow: View {
    let filled: Int
    var size: CGFloat = 28

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { index in
                ArtImage(name: index < filled ? "ui_star_filled" : "ui_star_empty")
                    .frame(width: size, height: size)
            }
        }
    }
}
