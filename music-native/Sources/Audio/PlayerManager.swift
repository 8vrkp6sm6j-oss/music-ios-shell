import AVFoundation
import Combine

/// 本地音频播放管理：AVAudioPlayer 播放当前歌曲。
final class PlayerManager: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published var currentSong: Song?
    @Published var isPlaying = false

    private var player: AVAudioPlayer?

    func play(_ song: Song, url: URL) {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)

            let player = try AVAudioPlayer(contentsOf: url)
            player.delegate = self
            self.player = player
            player.prepareToPlay()
            player.play()

            currentSong = song
            isPlaying = true
        } catch {
            isPlaying = false
            currentSong = nil
        }
    }

    func toggle() {
        guard let player = player else { return }
        if player.isPlaying {
            player.pause()
            isPlaying = false
        } else {
            player.play()
            isPlaying = true
        }
    }

    func stop() {
        player?.stop()
        player = nil
        currentSong = nil
        isPlaying = false
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        DispatchQueue.main.async {
            self.isPlaying = false
            self.currentSong = nil
        }
    }
}
