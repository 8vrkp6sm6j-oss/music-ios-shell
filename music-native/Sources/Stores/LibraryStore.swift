import Foundation
import Combine

/// 本地歌曲库：音频存沙盒 Documents/library，元数据存 library.json。
/// 重开 App 从文件目录读，不依赖 WebView 存储。
final class LibraryStore: ObservableObject {
    @Published var songs: [Song] = []

    private let fm = FileManager.default
    private var libraryDir: URL {
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("library", isDirectory: true)
    }
    private var indexFile: URL {
        libraryDir.appendingPathComponent("library.json")
    }

    init() {
        load()
    }

    // MARK: - 读取索引

    func load() {
        guard let data = try? Data(contentsOf: indexFile) else { songs = []; return }
        if let decoded = try? JSONDecoder().decode([Song].self, from: data) {
            songs = decoded.sorted { $0.addedAt > $1.addedAt }
        } else {
            songs = []
        }
    }

    // MARK: - 导入音频

    /// 把选中的音频文件拷进 library，写回索引。返回导入后的歌曲。
    @discardableResult
    func importAudio(url: URL) throws -> Song {
        try ensureDir()

        let secureName = safeName(url.lastPathComponent)
        let id = UUID().uuidString
        let fileName = id + ".dat"
        let dest = libraryDir.appendingPathComponent(fileName)

        // 安全读取（跨 App 选的文件可能是临时副本）
        let didStart = url.startAccessingSecurityScopedResource()
        defer { if didStart { url.stopAccessingSecurityScopedResource() } }

        let data = try Data(contentsOf: url)
        try data.write(to: dest, options: .atomic)

        let song = Song(
            id: id,
            name: secureName,
            artist: "",
            duration: Song.duration(of: dest),
            fileName: fileName,
            size: Int64(data.count),
            addedAt: Date()
        )
        songs.insert(song, at: 0)
        persist()
        return song
    }

    // MARK: - 删除

    func remove(_ song: Song) {
        let file = libraryDir.appendingPathComponent(song.fileName)
        try? fm.removeItem(at: file)
        songs.removeAll { $0.id == song.id }
        persist()
    }

    // MARK: - 持久化

    private func persist() {
        guard let data = try? JSONEncoder().encode(songs) else { return }
        try? data.write(to: indexFile, options: .atomic)
    }

    private func ensureDir() throws {
        if !fm.fileExists(atPath: libraryDir.path) {
            try fm.createDirectory(at: libraryDir, withIntermediateDirectories: true)
        }
    }

    private func safeName(_ raw: String) -> String {
        var name = raw
        if let dot = name.lastIndex(of: ".") { name = String(name.prefix(upTo: dot)) }
        return name.isEmpty ? "未命名" : name
    }

    /// 歌曲音频在沙盒内的完整路径。
    func audioURL(for song: Song) -> URL {
        libraryDir.appendingPathComponent(song.fileName)
    }
}
