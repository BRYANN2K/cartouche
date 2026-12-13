import SwiftUI

struct LibraryGrid: View {
    @Bindable var model: LibraryModel
    let sections: [LibrarySection]
    let actions: GameActionRunner
    var compat: CompatibilityModel?

    @Environment(ConsoleCenter.self) private var consoles: ConsoleCenter?
    @Environment(ControlsCenter.self) private var controls: ControlsCenter?
    @Environment(StoreCenter.self) private var stores: StoreCenter?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var droppedCover: (game: Game, image: URL)?
    @State private var width: CGFloat = 0
    @FocusState private var focused: Bool

    // As the LazyVGrid below lays cards out: 12 + 16 points of padding, 132-point cards 16 apart
    static func columns(width: CGFloat) -> Int { max(1, Int((width - 28 + 16) / (132 + 16))) }

    var body: some View {
        let motion = Motion(reduceMotion: reduceMotion)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                LibraryNotices(model: model)
                VStack(alignment: .leading, spacing: 28) {
                    if let store = model.expiredStore {
                        ExpiredBanner(source: store)
                    }
                    ForEach(sections) { section in
                        VStack(alignment: .leading, spacing: 12) {
                            Group {
                                if let title = section.title {
                                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                                        Text(title).font(.system(size: 13, weight: .bold))
                                        Text(String(section.games.count))
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundStyle(Glass.label2)
                                    }
                                    .padding(.horizontal, 4)
                                    .accessibilityElement(children: .combine)
                                    .accessibilityAddTraits(.isHeader)
                                } else {
                                    Color.clear.accessibilityHidden(true)
                                }
                            }
                            .frame(height: section.title == nil ? 0 : 22, alignment: .bottomLeading)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 132), spacing: 16, alignment: .top)],
                                      alignment: .leading, spacing: 22) {
                                ForEach(section.games) { game in
                                    card(game, shape: section.shape)
                                }
                            }
                        }
                    }
                }
                .padding(EdgeInsets(top: 8, leading: 12, bottom: 24, trailing: 16))
                .animation(motion.grid, value: model.sort)
                .animation(motion.grid, value: model.showNotInstalled)
            }
        }
        .softScrollEdges(top: Glass.toolbarHeight + 24, bottom: 24)
        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) {
            width = $0
            controls?.couch.gridWidth = $0
        }
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow]) { press in
            let direction: CouchCommand.Direction = switch press.key {
            case .leftArrow: .left
            case .rightArrow: .right
            case .upArrow: .up
            default: .down
            }
            CouchNavigator.move(direction, in: model, columns: { _ in Self.columns(width: width) })
            return .handled
        }
        .onKeyPress(.return) {
            guard model.selectedGame != nil else { return .ignored }
            model.showPanel = true
            return .handled
        }
        .confirmationDialog(
            Text("Use this image as the cover of \(droppedCover?.game.name ?? "")?"),
            isPresented: Binding(get: { droppedCover != nil }, set: { if !$0 { droppedCover = nil } })
        ) {
            Button("Use as Cover") {
                if let drop = droppedCover { model.setCover(drop.image, for: drop.game.id) }
                droppedCover = nil
            }
            Button("Cancel", role: .cancel) { droppedCover = nil }
        } message: {
            Text("It replaces the cover from Steam until you choose Use the Original Cover.")
        }
    }

    private func card(_ game: Game, shape: CoverShape) -> some View {
        GameCard(
            game: game,
            isSelected: model.selectedGameID == game.id,
            isFavorite: model.isFavorite(game.id),
            override: model.coverOverride(for: game.id),
            onSelect: {
                model.select(game.id)
                focused = true
            },
            onFavorite: { model.toggleFavorite(game.id) },
            onDropCover: { droppedCover = (game, $0) },
            menu: { GameMenu.items(for: game, in: model, stores: stores, consoles: consoles) },
            perform: { actions.perform($0, on: game) },
            antiCheatBlocked: game.version != .mac && (compat.map { compat in
                compat.resolved(game, method: .wine).showsLinuxBlock(
                    (game.steamAppID ?? game.compatAppID).flatMap { compat.antiCheat(appID: $0) })
            } ?? false),
            antiCheatUnknown: model.antiCheatUnknown(game),
            layoutShape: shape
        )
    }
}

struct ExpiredBanner: View {
    let source: GameSource
    @Environment(StoreCenter.self) private var stores: StoreCenter?

    var body: some View {
        Banner(tint: .orange, symbol: "exclamationmark.triangle.fill",
               title: Text("Your \(source.name) session expired"),
               detail: Text("Your games still play. Sign in again to download and update them.")) {
            Button("Sign In Again") {
                if let stores { Task { await stores.beginSignIn(source) } }
            }
            .buttonStyle(.pillProminent)
            .disabled(stores == nil)
        }
    }
}

// The mockup's .banner: a tinted card with an icon, two lines and an action
struct Banner<Actions: View>: View {
    let tint: Color
    let symbol: String
    let title: Text
    let detail: Text
    @ViewBuilder let actions: () -> Actions

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 16))
                .foregroundStyle(tint)
                .padding(.top, 1)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                title.font(.system(size: 13, weight: .semibold))
                detail.font(.system(size: 12)).foregroundStyle(Glass.label2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            actions().frame(maxHeight: .infinity)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(12)
        .groupBackground(tint: tint)
        .accessibilityElement(children: .contain)
    }
}
