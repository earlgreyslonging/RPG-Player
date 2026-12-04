import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @StateObject private var library = GameLibrary()

    @State private var showImporter = false
    @State private var showKeyboard = false
    @State private var keyboardText = ""
    @FocusState private var keyboardFocused: Bool
    @State private var selectedGame: RPGGame?
    @State private var gameToDelete: RPGGame?
    @State private var showDeleteConfirmation = false
    @State private var showError = false
    @State private var errorMessage = ""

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
        NotificationCenter.default.post(name: Notification.Name("RPGKeyboardText"), object: keyboardText)
        keyboardText = ""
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

                    // MARK: - Game Library

                    if library.games.isEmpty {
                        Spacer()

                        VStack(spacing: 15) {
                            Image(systemName: "gamecontroller")
                                .font(.system(size: 65))
                                .foregroundStyle(gold)

                            Text("No games imported")
                                .font(.headline)
                                .foregroundStyle(.white)

                            Text("Import an RPG Maker game ZIP to begin.")
                                .font(.subheadline)
                                .foregroundStyle(.gray)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 20)

                        Spacer()

                    } else {
                        ScrollView {
                            VStack(spacing: 12) {
                                ForEach(library.games) { game in
                                    HStack(spacing: 14) {

                                        Image(
                                            systemName: "gamecontroller.fill"
                                        )
                                        .font(.system(size: 24))
                                        .foregroundStyle(gold)

                                        Text(game.name)
                                            .font(.headline)
                                            .foregroundStyle(.white)

                                        Spacer()

                                        Button {
                                            selectedGame = game
                                        } label: {
                                            Image(systemName: "play.fill")
                                                .font(.system(size: 20))
                                                .foregroundStyle(gold)
                                                .padding(10)
                                        }

                                        Button {
                                            gameToDelete = game
                                            showDeleteConfirmation = true
                                        } label: {
                                            Image(systemName: "trash")
                                                .foregroundStyle(.gray)
                                                .padding(10)
                                        }
                                    }
                                    .padding()
                                    .background(
                                        Color.white.opacity(0.06)
                                    )
                                    .cornerRadius(14)
                                    .overlay(
                                        RoundedRectangle(
                                            cornerRadius: 14
                                        )
                                        .stroke(
                                            gold.opacity(0.15),
                                            lineWidth: 1
                                        )
                                    )
                                }
                            }
                            .padding()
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

                    Text("Offline • No subscriptions • Escape keyboard compatibility build 18")
                        .font(.caption)
                        .foregroundStyle(.gray)
                        .padding(.bottom, 12)
                }
                .frame(maxWidth: .infinity)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .preferredColorScheme(.dark)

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

        .fullScreenCover(item: $selectedGame) { game in
            ZStack(alignment: .topTrailing) {

                Color.black.ignoresSafeArea()

                GameWebView(
                    gameURL: library.gameURL(game)
                )
                .ignoresSafeArea()

                ControllerOverlay(profile: game.name)
                .onReceive(NotificationCenter.default.publisher(for: Notification.Name("RPGShowKeyboard"))) { _ in showKeyboard.toggle(); keyboardFocused = showKeyboard }
                .overlay(alignment: .bottom) {
                    if showKeyboard {
                        VStack(spacing: 8) {
                            HStack {
                                TextField("Type character name", text: $keyboardText)
                                    .textFieldStyle(.roundedBorder)
                                    .focused($keyboardFocused)
                                    .autocorrectionDisabled()
                                    .onSubmit { sendKeyboardText() }
                                Button("Send") { sendKeyboardText() }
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
                        .onAppear { keyboardFocused = true }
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
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { selectedGame = nil }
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
        }
    }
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
