import Foundation
import SwiftUI
import ZIPFoundation

struct RPGGame: Identifiable, Codable {
    var id = UUID()
    var name: String
    var entryPath: String
}

@MainActor
final class GameLibrary: ObservableObject {
    @Published var games: [RPGGame] = []

    let root: URL

    init() {
        root = FileManager.default.urls(
            for: .documentDirectory,
            in: .userDomainMask
        )[0].appendingPathComponent("Games")

        try? FileManager.default.createDirectory(
            at: root,
            withIntermediateDirectories: true
        )

        loadLibrary()
    }

    func importGame(from source: URL) throws {
        let access = source.startAccessingSecurityScopedResource()

        defer {
            if access {
                source.stopAccessingSecurityScopedResource()
            }
        }

        let id = UUID()
        let destination = root.appendingPathComponent(id.uuidString)

        try FileManager.default.createDirectory(
            at: destination,
            withIntermediateDirectories: true
        )

        do {
            try FileManager.default.unzipItem(
                at: source,
                to: destination
            )

            guard let entry = findIndex(in: destination) else {
                throw NSError(
                    domain: "RPGPlayer",
                    code: 1,
                    userInfo: [
                        NSLocalizedDescriptionKey:
                        "No RPG Maker index.html found."
                    ]
                )
            }

            let game = RPGGame(
                id: id,
                name: source.deletingPathExtension().lastPathComponent,
                entryPath: String(
                    entry.path.dropFirst(destination.path.count + 1)
                )
            )

            games.append(game)
            saveLibrary()
        } catch {
            try? FileManager.default.removeItem(at: destination)
            throw error
        }
    }

    func gameURL(_ game: RPGGame) -> URL {
        let folder = root.appendingPathComponent(game.id.uuidString)
        return findIndex(in: folder) ?? folder.appendingPathComponent(game.entryPath)
    }

    private func findIndex(in folder: URL) -> URL? {
        let files = FileManager.default.enumerator(
            at: folder,
            includingPropertiesForKeys: nil
        )

        while let file = files?.nextObject() as? URL {
            if file.lastPathComponent.lowercased() == "index.html" && FileManager.default.fileExists(atPath: file.deletingLastPathComponent().appendingPathComponent("js/libs/pixi.js").path) && FileManager.default.fileExists(atPath: file.deletingLastPathComponent().appendingPathComponent("data/System.json").path) {
                return file
            }
        }

        return nil
    }

    func deleteGame(_ game: RPGGame) {
        try? FileManager.default.removeItem(
            at: root.appendingPathComponent(game.id.uuidString)
        )

        games.removeAll { $0.id == game.id }
        saveLibrary()
    }

    private func saveLibrary() {
        if let data = try? JSONEncoder().encode(games) {
            try? data.write(
                to: root.appendingPathComponent("library.json"),
                options: .atomic
            )
        }
    }

    private func loadLibrary() {
        let url = root.appendingPathComponent("library.json")

        if let data = try? Data(contentsOf: url),
           let saved = try? JSONDecoder().decode(
               [RPGGame].self,
               from: data
           ) {
            games = saved
        }
    }
}