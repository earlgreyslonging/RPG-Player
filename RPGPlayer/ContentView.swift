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

                    Text("Offline • No subscriptions • Audio recovery build 11")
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

                VStack {
                    Spacer()
                    HStack(alignment: .bottom) {
                        VStack(spacing: 3) {
                            gameKey("▲", "up")
                            HStack(spacing: 3) { gameKey("◀", "left"); gameKey("▼", "down"); gameKey("▶", "right") }
                        }
                        Spacer()
                        Button {
                            showKeyboard.toggle()
                            keyboardFocused = showKeyboard
                        } label: {
                            Image(systemName: "keyboard").foregroundStyle(gold).padding(12).background(Color.black.opacity(0.8)).cornerRadius(9)
                        }
                        Button {
                            NotificationCenter.default.post(name: Notification.Name("RPGRestoreAudio"), object: nil)
                        } label: {
                            Image(systemName: "speaker.wave.2.fill")
                                .foregroundStyle(gold).padding(12)
                                .background(Color.black.opacity(0.8)).cornerRadius(9)
                        }
                        .accessibilityLabel("Restore Audio")
                        gameKey("Back", "escape")
                        gameKey("OK", "ok")
                    }
                }
                .padding(12)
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