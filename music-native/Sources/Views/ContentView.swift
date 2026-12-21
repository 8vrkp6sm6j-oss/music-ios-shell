import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @StateObject private var library = LibraryStore()
    @StateObject private var player = PlayerManager()
    @State private var showImporter = false

    var body: some View {
        NavigationStack {
            List {
                if library.songs.isEmpty {
                    ContentUnavailableView(
                        "还没有本地音乐",
                        systemImage: "music.note",
                        description: Text("点右上角导入音频，歌曲会存在手机文件夹里")
                    )
                } else {
                    ForEach(library.songs) { song in
                        SongRow(
                            song: song,
                            isCurrent: player.currentSong?.id == song.id,
                            isPlaying: player.isPlaying
                        )
                        .contentShape(Rectangle())
                        .onTapGesture { play(song) }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) { library.remove(song) } label: {
                                Label("删除", systemImage: "trash")
                            }
                        }
                    }
                }
            }
            .navigationTitle("本地音乐")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showImporter = true } label: {
                        Label("导入", systemImage: "square.and.arrow.down")
                    }
                }
            }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.audio],
                allowsMultipleSelection: true
            ) { result in
                handleImport(result)
            }
            .safeAreaInset(edge: .bottom) {
                if let song = player.currentSong {
                    NowPlayingBar(song: song, isPlaying: player.isPlaying) { player.toggle() }
                        .padding(.horizontal)
                        .padding(.bottom, 8)
                }
            }
        }
    }

    private func play(_ song: Song) {
        if player.currentSong?.id == song.id {
            player.toggle()
        } else {
            player.play(song, url: library.audioURL(for: song))
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result else { return }
        for url in urls {
            try? library.importAudio(url: url)
        }
    }
}

struct SongRow: View {
    let song: Song
    let isCurrent: Bool
    let isPlaying: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: isPlaying && isCurrent ? "waveform" : "music.note")
                .foregroundColor(isCurrent ? .accentColor : .secondary)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 3) {
                Text(song.name).lineLimit(1)
                Text(formatDuration(song.duration))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Spacer()
            if isCurrent {
                Image(systemName: isPlaying ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    .foregroundColor(.accentColor)
            }
        }
    }

    private func formatDuration(_ sec: Double) -> String {
        guard sec.isFinite, sec > 0 else { return "0:00" }
        let m = Int(sec) / 60
        let s = Int(sec) % 60
        return String(format: "%d:%02d", m, s)
    }
}

struct NowPlayingBar: View {
    let song: Song
    let isPlaying: Bool
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("正在播放").font(.caption).foregroundColor(.secondary)
                Text(song.name).lineLimit(1)
            }
            Spacer()
            Button(action: onToggle) {
                Image(systemName: isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.title)
            }
        }
        .padding(12)
        .background(.ultraThinMaterial)
        .cornerRadius(14)
    }
}
