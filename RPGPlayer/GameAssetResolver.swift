import Foundation

enum GameAssetResolver {
    static func file(in root: URL, at relativePath: String) -> URL? {
        let components = relativePath.split(separator: "/", omittingEmptySubsequences: false)
        guard components.allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." }),
              !relativePath.contains("\\"), !relativePath.contains("\0") else { return nil }

        let root = root.standardizedFileURL.resolvingSymlinksInPath()
        let direct = root.appendingPathComponent(relativePath).resolvingSymlinksInPath()
        guard contains(direct, in: root) else { return nil }
        if isFile(direct) { return direct }
        return caseFoldedFile(in: root, components: components)
    }

    // Called only after the direct path misses. Walk one directory at a time so
    // case collisions in unrelated subdirectories cannot select the wrong file.
    private static func caseFoldedFile(in root: URL, components: [Substring]) -> URL? {
        var directory = root
        for component in components {
            guard let entries = try? FileManager.default.contentsOfDirectory(atPath: directory.path) else {
                return nil
            }
            let name = String(component)
            let match: String
            if entries.contains(name) {
                match = name
            } else {
                let matches = entries.filter { $0.caseInsensitiveCompare(name) == .orderedSame }
                guard matches.count == 1, let unique = matches.first else { return nil }
                match = unique
            }
            directory = directory.appendingPathComponent(match).resolvingSymlinksInPath()
            guard contains(directory, in: root) else { return nil }
        }
        return isFile(directory) ? directory : nil
    }

    private static func contains(_ url: URL, in root: URL) -> Bool {
        url.path.hasPrefix(root.path + "/")
    }

    private static func isFile(_ url: URL) -> Bool {
        var directory: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &directory) && !directory.boolValue
    }
}
