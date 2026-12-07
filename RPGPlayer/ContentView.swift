import SwiftUI
import UniformTypeIdentifiers
import PhotosUI
import UIKit

struct ContentView: View {
    @StateObject private var library = GameLibrary()

    @State private var showImporter = false
    @State private var showKeyboard = false
    @State private var keyboardText = ""
    @State private var keyboardOverlap: CGFloat = 0
    @FocusState private var keyboardFocused: Bool
    @State private var selectedGame: RPGGame?
    @State private var gameToDelete: RPGGame?
    @State private var showDeleteConfirmation = false
    @State private var showError = false
    @State private var errorMessage = ""

    @State private var launchPhase = 0
    @State private var launchStart = Date()
    @State private var launchArtwork: UIImage?
    @State private var launchReady = false
    @State private var launchFallback = false
    @State private var playFrame = CGRect.zero
    @State private var measuredPlayFrame = CGRect.zero
    @State private var search = ""
    @State private var favoritesOnly = false
    @State private var gridMode = true
    @State private var detailGame: RPGGame?
    @State private var artworkGame: RPGGame?
    @State private var photo: PhotosPickerItem?
    @State private var showPhotos = false
    @State private var renameGame: RPGGame?
    @State private var newTitle = ""
    @AppStorage("library.metadata.v1") private var metadataData = Data()
    private struct Metadata: Codable {
        var title: String? = nil
        var favorite = false
        var lastPlayed: Date? = nil
    }
    private var metadata: [String: Metadata] {
        (try? JSONDecoder().decode([String: Metadata].self, from: metadataData)) ?? [:]
    }
    private func info(_ game: RPGGame) -> Metadata { metadata[game.id.uuidString] ?? Metadata() }
    private func changeInfo(_ game: RPGGame, _ change: (inout Metadata) -> Void) {
        var all = metadata
        var value = info(game)
        change(&value)
        all[game.id.uuidString] = value
        if let data = try? JSONEncoder().encode(all) { metadataData = data }
    }
    private func titleFor(_ game: RPGGame) -> String { info(game).title ?? game.name }
    private func coverURL(_ game: RPGGame) -> URL {
        library.root.appendingPathComponent(game.id.uuidString).appendingPathComponent(".rpgplayer-cover.jpg")
    }
    private var visibleGames: [RPGGame] {
        library.games.filter { game in
            (!favoritesOnly || info(game).favorite) && (search.isEmpty || titleFor(game).localizedCaseInsensitiveContains(search))
        }
    }
    private func play(_ game: RPGGame) {
        guard launchPhase == 0 else { return }
        if detailGame == nil { detailGame = game; return }
        guard !measuredPlayFrame.isEmpty else { return }
        playFrame = measuredPlayFrame
        changeInfo(game) { $0.lastPlayed = Date() }
        launchFallback = false
        launchReady = false
        launchArtwork = UIImage(contentsOfFile: coverURL(game).path)
        launchStart = Date()
        launchPhase = 1
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.90) {
            guard launchPhase == 1, detailGame?.id == game.id else { return }
            selectedGame = game
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.38) {
            guard launchPhase == 1, detailGame?.id == game.id else { return }
            launchPhase = 5
            if launchReady { withAnimation(.easeInOut(duration: 0.65)) { launchPhase = 6 } }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 17) {
            if selectedGame?.id == game.id && launchPhase == 5 { launchFallback = true }
        }
    }
    private func closePlayer() {
        showKeyboard = false
        keyboardFocused = false
        keyboardOverlap = 0
        selectedGame = nil
        detailGame = nil
        launchPhase = 0
        playFrame = .zero
        measuredPlayFrame = .zero
        launchArtwork = nil
        launchReady = false
    }
    private func launchLayer(_ game: RPGGame, size: CGSize) -> some View {
        let landscape = size.width > size.height
        let h = min(landscape ? size.height * 0.57 : size.height * 0.30, 240)
        let w = h * 2 / 3
        let target = CGRect(x: landscape ? size.width * 0.20 : (size.width-w)/2,
                            y: landscape ? (size.height-h)/2 : size.height*0.25,
                            width: w, height: h)
        let source = playFrame.isEmpty ? measuredPlayFrame : playFrame
        return TimelineView(.animation(paused: launchPhase != 1)) { timeline in
            let t = launchPhase == 0 ? 0 : launchPhase >= 5 ? 2.38 : max(0, timeline.date.timeIntervalSince(launchStart))
            let press = min(1, t / 0.12)
            let expand = min(1, max(0, (t - 0.12) / 0.78))
            let shrink = min(1, max(0, (t - 0.90) / 1.008))
            let reveal = min(1, max(0, (t - 1.76) / 0.50))
            let full = CGRect(origin: .zero, size: size)
            let p = CGFloat(expand * expand * (3 - 2 * expand))
            let q = CGFloat(1 - pow(1 - shrink, 2.2))
            let pressed = source.insetBy(dx: source.width * 0.03 * CGFloat(press), dy: source.height * 0.03 * CGFloat(press))
            let zoom = max(max(source.midX, size.width-source.midX)*2/max(1,source.width),
                           max(source.midY, size.height-source.midY)*2/max(1,source.height))
            let scale = 0.94 + (zoom - 0.94) * p
            let expanded = CGRect(x: source.midX-source.width*scale/2, y: source.midY-source.height*scale/2, width: source.width*scale, height: source.height*scale)
            let rect = t < 0.12 ? pressed : t < 0.90 ? expanded : CGRect(x: full.minX+(target.minX-full.minX)*q, y: full.minY+(target.minY-full.minY)*q, width: full.width+(target.width-full.width)*q, height: full.height+(target.height-full.height)*q)
            ZStack(alignment: .topLeading) {
                if t >= 0.90 {
                    Color.black
                    if let artwork = launchArtwork {
                        Image(uiImage: artwork).resizable().scaledToFill().frame(width: size.width, height: size.height).clipped().scaleEffect(1.12).blur(radius: 24).opacity(0.38)
                    }
                }
                RoundedRectangle(cornerRadius: t < 0.12 ? 14 : t < 0.90 ? 14*(1-p) : 14*q)
                    .fill(gold)
                    .overlay {
                        if let artwork = launchArtwork {
                            Image(uiImage: artwork).resizable().scaledToFill().frame(width: max(1,rect.width), height: max(1,rect.height)).clipped().clipShape(RoundedRectangle(cornerRadius: 14*q)).opacity(reveal)
                        } else if reveal > 0 {
                            cover(game).opacity(reveal)
                        }
                    }
                    .overlay {
                        if t < 0.12 { Label("Play", systemImage: "play.fill").font(.headline).foregroundStyle(.black) }
                    }
                    .frame(width: max(1,rect.width), height: max(1,rect.height))
                    .position(x: rect.midX, y: rect.midY)
            if reveal > 0 {
                VStack(alignment: landscape ? .leading : .center, spacing: 12) {
                    Text(titleFor(game)).font(.title2.bold()).multilineTextAlignment(landscape ? .leading : .center)
                    HStack(spacing: 8) { ProgressView().tint(.white); Text("Starting your game…").font(.subheadline).foregroundStyle(.white.opacity(0.75)) }
                    if launchFallback {
                        Button("Show game") { withAnimation(.easeInOut(duration: 0.65)) { launchPhase = 6 } }.font(.caption).tint(gold)
                        Button("Cancel") { closePlayer() }.font(.caption).tint(.gray)
                    }
                }
                .frame(width: landscape ? size.width*0.42 : size.width*0.85, alignment: landscape ? .leading : .center)
                .position(x: landscape ? target.maxX + size.width*0.23 : size.width/2, y: landscape ? size.height/2 : target.maxY+85)
                .opacity(reveal)
            }
            }.frame(width:size.width,height:size.height).clipped()
        }
    }
    private func cover(_ game: RPGGame) -> some View {
        GeometryReader { geo in
            ZStack {
                LinearGradient(colors: [Color(white: 0.19), .black], startPoint: .topLeading, endPoint: .bottomTrailing)
                if let image = UIImage(contentsOfFile: coverURL(game).path) {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: "gamecontroller.fill").font(.largeTitle).foregroundStyle(gold)
                        Text(titleFor(game)).font(.headline).multilineTextAlignment(.center).padding(8)
                    }
                }
            }.frame(width: geo.size.width, height: geo.size.height).clipped()
        }.clipShape(RoundedRectangle(cornerRadius: 14))
    }
    private func editTitle(_ game: RPGGame) {
        newTitle = titleFor(game)
        renameGame = game
    }
    private func chooseCover(_ game: RPGGame) {
        artworkGame = game
        photo = nil
        showPhotos = true
    }
    private func tile(_ game: RPGGame) -> some View {
        Button { detailGame = game } label: {
            VStack(alignment: .leading, spacing: 7) {
                cover(game).aspectRatio(2.0/3.0, contentMode: .fit)
                    .overlay(alignment: .topTrailing) {
                        if info(game).favorite { Image(systemName: "heart.fill").foregroundStyle(gold).padding(9).background(.black.opacity(0.65), in: Circle()).padding(6) }
                    }
                Text(titleFor(game)).font(.headline).lineLimit(2)
                Text("Installed").font(.caption).foregroundStyle(.gray)
            }.foregroundStyle(.white)
        }.buttonStyle(.plain)
        .contextMenu {
            Button("Play", systemImage: "play.fill") { play(game) }
            Button("Change cover", systemImage: "photo") { chooseCover(game) }
            Button("Rename", systemImage: "pencil") { editTitle(game) }
            Button(info(game).favorite ? "Remove favorite" : "Favorite", systemImage: "heart") { changeInfo(game) { $0.favorite.toggle() } }
            Button("Delete", systemImage: "trash", role: .destructive) { gameToDelete = game; showDeleteConfirmation = true }
        }
    }

    private let gold = Color(
        red: 1.0,
        green: 0.84,
        blue: 0.0
    )

    private func gameKey(_ title: String, _ key: String) -> some View {
        Button {
            NotificationCenter.default.post(name: Notification.Name("RPGGameInput"), object: key)
        } label: {
            Text(title).font(.headline).foregroundStyle(gold)
                .frame(minWidth: 44, minHeight: 44)
                .background(Color.black.opacity(0.8))
                .cornerRadius(9)
        }
        .buttonStyle(.plain)
    }

    private func sendKeyboardText() {
        
        keyboardFocused = false
        showKeyboard = false
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                VStack(spacing: 20) {

                    // MARK: - Main Logo

                    VStack(spacing: 0) {
                        HStack(alignment: .center, spacing: 5) {
                            Text("★")
                                .font(.system(size: 23))

                            Text("RPGPLAYER")
                                .font(.custom("New", size: 52))

                            Text("★")
                                .font(.system(size: 23))
                        }
                        .foregroundStyle(gold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)

                        Text("EARL GREYS GAME LIBRARY")
                            .font(.custom("Baskerville", size: 16))
                            .tracking(1.2)
                            .foregroundStyle(.gray)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .padding(.top, 14)

                        HStack(spacing: 8) {
                            Rectangle()
                                .fill(
                                    LinearGradient(
                                        colors: [.clear, .gray],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(height: 1)

                            Image(systemName: "sparkle")
                                .font(.system(size: 10))
                                .foregroundStyle(.gray)

                            Rectangle()
                                .fill(
                                    LinearGradient(
                                        colors: [.gray, .clear],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(height: 1)
                        }
                        .frame(maxWidth: 260)
                        .padding(.top, 10)
                    }
                    .frame(
                        maxWidth: .infinity,
                        alignment: .center
                    )
                    .padding(.horizontal, 20)
                    .padding(.top, 30)

                    HStack {
                        Image(systemName: "magnifyingglass").foregroundStyle(.gray)
                        TextField("Search your library", text: $search)
                        Button { gridMode.toggle() } label: { Image(systemName: gridMode ? "list.bullet" : "square.grid.2x2").foregroundStyle(gold) }
                    }.padding(12).background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12)).padding(.horizontal, 20)
                    HStack {
                        Button("All games") { favoritesOnly = false }.tint(favoritesOnly ? .gray : gold)
                        Button("Favorites") { favoritesOnly = true }.tint(favoritesOnly ? gold : .gray)
                        Spacer()
                        Text("\(visibleGames.count) games").font(.caption).foregroundStyle(.gray)
                    }.buttonStyle(.bordered).padding(.horizontal, 20)
                    ScrollView {
                        if visibleGames.isEmpty {
                            Text("No games to display").foregroundStyle(.gray).padding(40)
                        } else if gridMode {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 16)], spacing: 20) {
                                ForEach(visibleGames) { game in tile(game) }
                            }.padding(.horizontal, 20)
                        } else {
                            VStack(spacing: 12) {
                                ForEach(visibleGames) { game in
                                    Button { detailGame = game } label: {
                                        HStack(spacing: 14) {
                                            cover(game).frame(width: 64, height: 90)
                                            Text(titleFor(game)).foregroundStyle(.white)
                                            Spacer()
                                            if info(game).favorite { Image(systemName: "heart.fill").foregroundStyle(gold) }
                                            Image(systemName: "chevron.right").foregroundStyle(.gray)
                                        }.padding(8).background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
                                    }.buttonStyle(.plain)
                                }
                            }.padding(.horizontal, 20)
                        }
                    }

                    // MARK: - Import Button

                    Button {
                        showImporter = true
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "plus")

                            Text("Import Game")
                                .font(.headline)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(16)
                        .background(gold)
                        .foregroundStyle(.black)
                        .cornerRadius(12)
                    }
                    .padding(.horizontal, 20)

                    // MARK: - Footer

                    Text("Offline • No subscriptions • Build \(GameWebView.buildNumber)")
                        .font(.caption)
                        .foregroundStyle(.gray)
                        .padding(.bottom, 12)
                }
                .frame(maxWidth: .infinity)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .preferredColorScheme(.dark)

        .fullScreenCover(item: $detailGame, onDismiss: { closePlayer() }) { game in
            GeometryReader { geo in
            ZStack {
            if selectedGame != nil { player(game) }
            if launchPhase < 5 {
            ScrollView {
                VStack(spacing: 18) {
                    cover(game).frame(width: 190, height: 285)
                    Text(titleFor(game)).font(.largeTitle.bold()).multilineTextAlignment(.center)
                    if let date = info(game).lastPlayed { Text("Last played: " + date.formatted()).font(.caption).foregroundStyle(.gray) }
                    Button { play(game) } label: {
                        Label("Play", systemImage: "play.fill").font(.headline).frame(maxWidth: .infinity).padding().background(gold, in: RoundedRectangle(cornerRadius: 14)).foregroundStyle(.black)
                        .opacity(launchPhase == 0 ? 1 : 0)
                        .background(GeometryReader { buttonGeo in
                            Color.clear.preference(key: LaunchButtonFrame.self, value: buttonGeo.frame(in: .global))
                        })
                    }
                    Button { detailGame = nil; DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { chooseCover(game) } } label: { Label("Change cover", systemImage: "photo") }
                    Button { detailGame = nil; DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { editTitle(game) } } label: { Label("Rename game", systemImage: "pencil") }
                    Button { changeInfo(game) { $0.favorite.toggle() } } label: { Label(info(game).favorite ? "Remove favorite" : "Add to favorites", systemImage: "heart") }
                    Button("Close") { detailGame = nil }.foregroundStyle(.gray)
                }.padding(24).frame(maxWidth: .infinity)
            }.background(Color.black).preferredColorScheme(.dark).tint(gold)
            }
            if launchPhase < 6 && (!playFrame.isEmpty || !measuredPlayFrame.isEmpty) {
                launchLayer(game, size: geo.size)
                    .opacity(launchPhase == 0 ? 0 : 1)
                    .allowsHitTesting(launchPhase > 0)
            }
            }.frame(width: geo.size.width, height: geo.size.height)
             .onPreferenceChange(LaunchButtonFrame.self) { frame in
                 guard launchPhase == 0, !frame.isEmpty else { return }
                 let origin = geo.frame(in: .global).origin
                 measuredPlayFrame = frame.offsetBy(dx: -origin.x, dy: -origin.y)
             }
             .onReceive(NotificationCenter.default.publisher(for: Notification.Name("RPGLaunchReady"))) { _ in
                 launchReady = true
                 if launchPhase == 5 { withAnimation(.easeInOut(duration: 0.65)) { launchPhase = 6 } }
             }
            }.ignoresSafeArea().background(Color.black).interactiveDismissDisabled(launchPhase > 0)
        }
        .photosPicker(isPresented: $showPhotos, selection: $photo, matching: .images)
        .onChange(of: photo) { item in
            guard let item = item, let game = artworkGame else { return }
            Task {
                do {
                    guard let data = try await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else { throw CocoaError(.fileReadCorruptFile) }
                    let scale = min(1, 1000 / max(image.size.width, image.size.height))
                    let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
                    let resized = UIGraphicsImageRenderer(size: size).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
                    guard let jpeg = resized.jpegData(compressionQuality: 0.85) else { throw CocoaError(.fileWriteUnknown) }
                    try jpeg.write(to: coverURL(game), options: .atomic)
                    changeInfo(game) { _ in }
                    library.objectWillChange.send()
                } catch { errorMessage = error.localizedDescription; showError = true }
            }
        }
        .alert("Rename game", isPresented: Binding(get: { renameGame != nil }, set: { if !$0 { renameGame = nil } })) {
            TextField("Game title", text: $newTitle)
            Button("Save") {
                if let game = renameGame { changeInfo(game) { $0.title = newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : newTitle } }
                renameGame = nil
            }
            Button("Cancel", role: .cancel) { renameGame = nil }
        }

        // MARK: - ZIP Importer

        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.zip]
        ) { result in
            do {
                let url = try result.get()
                try library.importGame(from: url)
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
        }

        // MARK: - Error Alert

        .alert(
            "Import Failed",
            isPresented: $showError
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage)
        }

        // MARK: - Delete Confirmation

        .alert(
            "Delete Game?",
            isPresented: $showDeleteConfirmation
        ) {
            Button("Cancel", role: .cancel) {
                gameToDelete = nil
            }

            Button("Delete", role: .destructive) {
                if let game = gameToDelete {
                    library.deleteGame(game)
                }
                gameToDelete = nil
            }
        } message: {
            Text(
                "This will remove the imported game files and may remove its saved progress."
            )
        }

        // MARK: - Game Player

    }
    private func player(_ game: RPGGame) -> some View {
            ZStack(alignment: .topTrailing) {

                Color.black.ignoresSafeArea()

                GameWebView(
                    gameURL: library.gameURL(game)
                )
                .ignoresSafeArea()

                ControllerOverlay(profile: game.name)
                .onReceive(NotificationCenter.default.publisher(for: Notification.Name("RPGShowKeyboard"))) { _ in if showKeyboard { sendKeyboardText() } else { keyboardText = ""; showKeyboard = true; keyboardFocused = true } }
                .overlay(alignment: .bottom) {
                    if showKeyboard {
                        VStack(spacing: 8) {
                            HStack {
                                TextField("Type character name", text: $keyboardText)
                                    .textFieldStyle(.roundedBorder)
                                    .focused($keyboardFocused)
                                    .autocorrectionDisabled()
                                    .onChange(of: keyboardText) { value in
                                        NotificationCenter.default.post(name: Notification.Name("RPGKeyboardSync"), object: value)
                                    }
                                    .onSubmit { sendKeyboardText() }
                                Button("Done") { sendKeyboardText() }
                                Button("Hide") { keyboardFocused = false; showKeyboard = false }
                            }
                            HStack {
                                gameKey("↑", "up")
                                gameKey("↓", "down")
                                gameKey("←", "left")
                                gameKey("→", "right")
                                gameKey("Enter", "ok")
                                gameKey("Esc", "escape")
                                gameKey("⌫", "backspace")
                            }
                        }.padding(10).background(Color.black).foregroundStyle(gold)
                        .padding(.bottom, keyboardOverlap)
                        .onAppear {
                            NotificationCenter.default.post(name: Notification.Name("RPGKeyboardBegin"), object: nil)
                            keyboardFocused = true
                        }
                    }
                }

                Button {
                    NotificationCenter.default.post(name: Notification.Name("RPGCollectDiagnostics"), object: nil)
                } label: {
                    Text("DEBUG")
                        .font(.headline)
                        .foregroundStyle(gold)
                        .padding(12)
                        .background(Color.black)
                }
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                Button {
                    NotificationCenter.default.post(name: Notification.Name("RPGCopyDiagnostics"), object: nil)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { closePlayer() }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(.white)
                        .padding(10)
                        .background(
                            Color.black.opacity(0.5)
                        )
                        .clipShape(Circle())
                }
                .padding()
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
                guard let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect,
                      let window = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).flatMap({ $0.windows }).first(where: { $0.isKeyWindow }) else { return }
                let local = window.convert(frame, from: window.screen.coordinateSpace)
                keyboardOverlap = max(0, window.bounds.intersection(local).height)
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in keyboardOverlap = 0 }
    }
}

private struct LaunchButtonFrame: PreferenceKey {
    static var defaultValue = CGRect.zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) { let next = nextValue(); if !next.isEmpty { value = next } }
}
private struct PadControl: Codable, Identifiable {
    var id = UUID()
    var label: String
    var keys: [String]
    var x: Double
    var y: Double
    var size: Double = 48
    var opacity: Double = 0.65
    var pad: Bool = false
}

private struct ControllerOverlay: View {
    let profile: String
    @State private var controls: [PadControl] = []
    @State private var editing = false
    @State private var settingsExpanded = true
    @State private var hidden = false
    @State private var selected: UUID?
    @State private var held: [UUID: Set<String>] = [:]
    private var keys: [String] {
        var result: [String] = ["ok","escape","up","down","left","right","backspace","space","shift","control","alt","tab","pageup","pagedown","home","end","insert","delete","capslock","numlock","meta"]
        result.append(contentsOf: "abcdefghijklmnopqrstuvwxyz0123456789`-=[]\\;',./".map { String($0) })
        result.append(contentsOf: (1...12).map { "f\($0)" })
        result.append(contentsOf: (0...9).map { "num\($0)" })
        result.append(contentsOf: ["numadd","numsubtract","nummultiply","numdivide","numenter","unassigned"])
        return result
    }
    private var storage: String { "controller.v1." + profile }
    private func send(_ key: String, _ phase: String = "tap") {
        guard key != "unassigned" else { return }
        NotificationCenter.default.post(name: Notification.Name("RPGGameInput"), object: phase + ":" + key)
    }
    private func defaults() -> [PadControl] {
        [PadControl(label:"D-pad",keys:["up","left","right","down"],x:0.15,y:0.72,size:144,pad:true),
         PadControl(label:"OK",keys:["ok"],x:0.91,y:0.78),
         PadControl(label:"Back",keys:["escape"],x:0.81,y:0.78)]
    }
    private func save() {
        if let data = try? JSONEncoder().encode(controls) { UserDefaults.standard.set(data,forKey:storage) }
    }
    private func release(_ id: UUID) {
        for key in held[id] ?? [] { send(key,"up") }
        held[id] = nil
    }
    private func change(_ c: PadControl, _ point: CGPoint) {
        let dx = point.x - c.size/2, dy = point.y - c.size/2
        var next = Set<String>()
        if c.pad {
            let distance = hypot(dx,dy)
            if distance > c.size*0.13 {
                if abs(dx) > distance*0.38 { next.insert(c.keys[dx < 0 ? 1 : 2]) }
                if abs(dy) > distance*0.38 { next.insert(c.keys[dy < 0 ? 0 : 3]) }
            }
        } else { next = Set(c.keys) }
        let previous = held[c.id] ?? []
        for key in previous.subtracting(next) { send(key,"up") }
        for key in next.subtracting(previous) { send(key,"down") }
        held[c.id] = next
    }
    @ViewBuilder
    private func controlView(_ binding: Binding<PadControl>, canvas: CGSize) -> some View {
                        let c = binding.wrappedValue
        let id = c.id
                        ZStack {
                            if c.pad {
                                ForEach(0..<4) { i in
                                    let offsets: [CGSize] = [.init(width:0,height:-0.32),.init(width:-0.32,height:0),.init(width:0.32,height:0),.init(width:0,height:0.32)]
                                    Circle().fill(.white.opacity(0.12))
                                        .overlay(Circle().stroke(.white.opacity(0.8),lineWidth:1.5))
                                        .overlay(Text(["↑","←","→","↓"][i]).foregroundStyle(.white))
                                        .frame(width:c.size*0.32,height:c.size*0.32)
                                        .offset(x:offsets[i].width*c.size,y:offsets[i].height*c.size)
                                }
                            } else {
                                Circle().fill(.black.opacity(0.35)).overlay(Circle().stroke(.white,lineWidth:1))
                                Text(c.label).font(.caption.bold()).foregroundStyle(.white)
                            }
                        }
                        .frame(width:c.size,height:c.size)
                        .opacity(c.opacity)
                        .contentShape(Rectangle())
                        .overlay { if editing { Rectangle().stroke(selected == id ? Color.yellow : Color.white.opacity(0.4),style:StrokeStyle(lineWidth:1,dash:[4])) } }
                        .gesture(DragGesture(minimumDistance:0,coordinateSpace:.local)
                            .onChanged { v in
                                if editing {
                                    selected = id
                                    binding.wrappedValue.x = min(0.95,max(0.05,c.x + Double(v.location.x-c.size/2)/Double(max(1,canvas.width))))
                                    binding.wrappedValue.y = min(0.95,max(0.05,c.y + Double(v.location.y-c.size/2)/Double(max(1,canvas.height))))
                                } else { change(c,v.location) }
                            }
                            .onEnded { _ in release(id); save() })
                        .position(x:c.x*canvas.width,y:c.y*canvas.height)
    }
    private var toolbar: some View {
                HStack {
                    Button(editing ? "Done" : "Edit") { editing.toggle(); if editing { settingsExpanded = true }; save() }
                    Button(hidden ? "Show" : "Hide") { hidden.toggle() }
                    if editing {
                        Button("+ Key") { let c = PadControl(label:"Z",keys:["z"],x:0.5,y:0.5); controls.append(c); selected=c.id }
                        Button("+ D-pad") { let c = PadControl(label:"D-pad",keys:["up","left","right","down"],x:0.3,y:0.5,size:144,pad:true); controls.append(c); selected=c.id }
                        Button("Reset") { controls=defaults(); selected=nil; save() }
                        Button { settingsExpanded.toggle() } label: { Image(systemName: settingsExpanded ? "chevron.up" : "slider.horizontal.3") }.accessibilityLabel(settingsExpanded ? "Collapse settings" : "Expand settings")
                    }
                    Button { NotificationCenter.default.post(name:Notification.Name("RPGRestoreAudio"),object:nil) } label: { Image(systemName:"speaker.wave.2") }
                    Button { NotificationCenter.default.post(name:Notification.Name("RPGShowKeyboard"),object:nil) } label: { Image(systemName:"keyboard") }
                }.font(.caption.bold()).padding(8).background(.black.opacity(0.75)).cornerRadius(10).foregroundStyle(.yellow)
    }
    private func editor(_ index: Int) -> some View {
                    VStack(alignment:.leading,spacing:6) {
                        TextField("Label",text:$controls[index].label)
                        ForEach(0..<controls[index].keys.count,id:\.self) { i in
                            Picker(controls[index].pad ? ["Up","Left","Right","Down"][i] : "Key",selection:$controls[index].keys[i]) {
                                ForEach(keys,id:\.self) { Text($0).tag($0) }
                            }.pickerStyle(.menu)
                        }
                        HStack { Text("Size"); Slider(value:$controls[index].size,in:32...220) }
                        HStack { Text("Opacity"); Slider(value:$controls[index].opacity,in:0.15...1) }
                        HStack {
                            Button("Duplicate") { var copy=controls[index]; copy.id=UUID(); copy.x=min(0.9,copy.x+0.08); controls.append(copy); selected=copy.id }
                            Button("Remove",role:.destructive) { controls.remove(at:index); selected=nil; save() }
                        }
                    }.font(.caption).padding(10).frame(maxWidth:340).background(.black.opacity(0.95)).cornerRadius(10)
    }
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                if !hidden || editing {
                    ForEach($controls) { binding in
                        controlView(binding, canvas: geo.size)
                    }
                }
                VStack(spacing: 3) {
                    toolbar
                    if editing && settingsExpanded {
                        if let index = controls.firstIndex(where: { $0.id == selected }) {
                            ScrollView {
                                editor(index)
                            }
                            .frame(maxWidth: 340, maxHeight: min(geo.size.height * 0.65, 280))
                            .fixedSize(horizontal: false, vertical: true)
                        } else {
                            Text("Select a control to configure it")
                                .font(.caption)
                                .padding(8)
                                .background(.black.opacity(0.85))
                                .cornerRadius(8)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
        .onAppear { if let data=UserDefaults.standard.data(forKey:storage), let saved=try? JSONDecoder().decode([PadControl].self,from:data) { controls=saved } else { controls=defaults() } }
        .onDisappear { for id in Array(held.keys) { release(id) }; save() }
    }
}
