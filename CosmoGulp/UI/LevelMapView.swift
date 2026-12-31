import SwiftUI

struct LevelMapView: View {
    @ObservedObject var model: AppModel

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 5)

    var body: some View {
        ZStack {
            RoomBackdrop(imageName: "bg_playroom_screen")
            VStack(spacing: 10) {
                HStack {
                    Button {
                        SoundPlayer.shared.play(.tap)
                        model.openTitle()
                    } label: {
                        ArtImage(name: "ui_button_pause")
                            .frame(width: 52, height: 52)
                            .overlay {
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 18, weight: .black))
                                    .foregroundStyle(.white)
                            }
                    }
                    .accessibilityIdentifier("mapBackButton")

                    Spacer()
                    Text("Toy Rooms")
                        .font(.system(size: 28, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .shadow(radius: 3)
                    Spacer()
                    coinPill
                }
                .padding(.horizontal, 14)
                .padding(.top, 8)

                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 18, pinnedViews: [.sectionHeaders]) {
                            ForEach(0..<40, id: \.self) { section in
                                let start = section * 25 + 1
                                let end = min(LevelGenerator.levelCount, start + 24)
                                Section {
                                    LazyVGrid(columns: columns, spacing: 10) {
                                        ForEach(start...end, id: \.self) { level in
                                            levelCell(level)
                                                .id(level)
                                        }
                                    }
                                    .padding(.horizontal, 12)
                                } header: {
                                    sectionHeader(start: start)
                                }
                            }
                        }
                        .padding(.bottom, 28)
                    }
                    .accessibilityIdentifier("levelMap")
                    .onAppear {
                        proxy.scrollTo(model.progress.highestUnlocked, anchor: .center)
                    }
                }
            }
        }
    }

    private var coinPill: some View {
        ZStack {
            ArtImage(name: "ui_coin_pill")
                .frame(width: 118, height: 42)
            Text("\(model.progress.coins)")
                .font(.system(size: 14, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .offset(x: 6)
        }
    }

    private func sectionHeader(start: Int) -> some View {
        let theme = RoomTheme.theme(forLevel: start)
        return Text("\(theme.displayName)  \(start)–\(min(start + 24, LevelGenerator.levelCount))")
            .font(.system(size: 16, weight: .heavy, design: .rounded))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.black.opacity(0.28))
    }

    private func levelCell(_ level: Int) -> some View {
        let unlocked = model.progress.isUnlocked(level)
        let stars = model.progress.stars(for: level)
        let boss = LevelGenerator.bossKind(for: level)
        return Button {
            guard unlocked else { return }
            SoundPlayer.shared.play(.tap)
            model.startLevel(level)
        } label: {
            VStack(spacing: 4) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(unlocked ? Color(red: 0.45, green: 0.28, blue: 0.86) : Color.gray.opacity(0.55))
                        .overlay {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(boss == nil ? Color.white.opacity(0.35) : Color.yellow, lineWidth: boss == nil ? 1 : 2)
                        }
                    if unlocked {
                        Text("\(level)")
                            .font(.system(size: 16, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                    } else {
                        Image(systemName: "lock.fill")
                            .foregroundStyle(.white.opacity(0.9))
                    }
                }
                .frame(height: 52)
                StarRow(filled: stars, size: 12)
            }
        }
        .buttonStyle(SpringPressStyle())
        .disabled(!unlocked)
        .accessibilityIdentifier("level-\(level)")
    }
}
