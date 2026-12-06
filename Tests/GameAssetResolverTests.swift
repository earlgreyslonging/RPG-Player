import Foundation

@main
enum GameAssetResolverTests {
    static func main() throws {
        let fm = FileManager.default
        let fixture = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let root = fixture.appendingPathComponent("game")
        let pictures = root.appendingPathComponent("Img/Pictures")
        let outside = fixture.appendingPathComponent("game-other")
        try fm.createDirectory(at: pictures, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: fixture) }
        try fm.createDirectory(at: outside, withIntermediateDirectories: true)
        let bytes = Data([0x52, 0x50, 0x47, 0x4D, 0x56])
        let image = pictures.appendingPathComponent("Sample.rpgmvp")
        try bytes.write(to: image)
        try bytes.write(to: outside.appendingPathComponent("secret.rpgmvp"))
        try fm.createSymbolicLink(at: root.appendingPathComponent("Escape"), withDestinationURL: outside)

        for path in ["Img/Pictures/Sample.rpgmvp", "img/pictures/sample.rpgmvp"] {
            guard let url = GameAssetResolver.file(in: root, at: path),
                  try Data(contentsOf: url) == bytes else {
                fatalError("Could not resolve encrypted image: \(path)")
            }
        }
        for path in ["Img/Pictures/absent.png", "Img/Pictures", "../game-other/secret.rpgmvp",
                     "Img//Pictures/Sample.rpgmvp", "Escape/secret.rpgmvp", "escape/secret.rpgmvp"] {
            precondition(GameAssetResolver.file(in: root, at: path) == nil, "Unexpected match: \(path)")
        }

        // On volumes that support distinct case spellings, an exact match wins
        // and a request matching both alternatives must be rejected.
        let lower = pictures.appendingPathComponent("sample.rpgmvp")
        if !fm.fileExists(atPath: lower.path) {
            try Data([0]).write(to: lower)
            precondition(GameAssetResolver.file(in: root, at: "Img/Pictures/SAMPLE.rpgmvp") == nil)
            guard let exact = GameAssetResolver.file(in: root, at: "Img/Pictures/sample.rpgmvp"),
                  try Data(contentsOf: exact) == Data([0]) else { fatalError("Exact match did not win") }
        }
        print("Game asset resolver regression tests passed")
    }
}
