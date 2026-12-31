import SwiftUI

struct TitleView: View {
    @ObservedObject var model: AppModel
    @State private var holeSpin = false
    @State private var holePulse = false

    var body: some View {
        ZStack {
            RoomBackdrop(imageName: "bg_toyroom_screen")
            LinearGradient(
                colors: [.black.opacity(0.08), .black.opacity(0.28)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 18) {
                Spacer(minLength: 24)
                ArtImage(name: "logo_cosmo_gulp")
                    .frame(maxWidth: 340)
                    .shadow(color: .purple.opacity(0.45), radius: 16, y: 6)
                    .accessibilityIdentifier("titleLogo")

                ZStack {
                    ArtImage(name: "hole_outer_glow")
                        .frame(width: 250, height: 250)
                        .opacity(0.9)
                    ArtImage(name: "hole_cosmic")
                        .frame(width: 196, height: 196)
                        .rotationEffect(.degrees(holeSpin ? 360 : 0))
                    ArtImage(name: "hole_rim_glow")
                        .frame(width: 214, height: 214)
                        .rotationEffect(.degrees(holeSpin ? -360 : 0))
                    ArtImage(name: "hole_core")
                        .frame(width: 78, height: 78)
                }
                .scaleEffect(holePulse ? 1.04 : 0.96)
                .accessibilityIdentifier("titleHole")

                ArtImage(name: "alien_happy")
                    .frame(height: 168)
                    .offset(y: -8)

                Text("Help Zib tidy the toy rooms")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(radius: 4)

                PrimaryArtButton(title: "Play") {
                    SoundPlayer.shared.play(.tap)
                    model.openMap()
                }
                .accessibilityIdentifier("playButton")
                .padding(.horizontal, 48)

                HStack(spacing: 16) {
                    Button {
                        model.toggleMute()
                    } label: {
                        Text(model.progress.muted ? "Sound Off" : "Sound On")
                            .font(.system(size: 16, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(.purple.opacity(0.72), in: Capsule())
                    }
                    .accessibilityIdentifier("muteButton")

                    Text("Level \(model.progress.highestUnlocked)")
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(.blue.opacity(0.7), in: Capsule())
                }

                Spacer(minLength: 20)
            }
            .padding(.horizontal, 16)
        }
        .onAppear {
            withAnimation(.linear(duration: 8).repeatForever(autoreverses: false)) {
                holeSpin = true
            }
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) {
                holePulse = true
            }
        }
    }
}
