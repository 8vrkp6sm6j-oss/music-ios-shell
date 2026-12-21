import AVFoundation
import Foundation
import Combine

/// 录音管理器：录一段参考样本（5–10 秒即可），存到沙盒 Documents。
final class AudioRecorder: ObservableObject {
    @Published var isRecording = false
    @Published var sampleURL: URL?
    @Published var sampleDuration: TimeInterval = 0
    @Published var errorMessage: String?

    private var recorder: AVAudioRecorder?
    private var timer: Timer?
    private var startTime: Date?

    private var docsDir: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    /// 参考样本保存路径。
    var sampleFileURL: URL {
        docsDir.appendingPathComponent("voice-sample.m4a")
    }

    func requestPermission(completion: @escaping (Bool) -> Void) {
        switch AVAudioSession.sharedInstance().recordPermission {
        case .granted:
            completion(true)
        case .denied:
            completion(false)
        case .undetermined:
            AVAudioSession.sharedInstance().requestRecordPermission { ok in
                DispatchQueue.main.async { completion(ok) }
            }
        @unknown default:
            completion(false)
        }
    }

    func startRecording() {
        requestPermission { [weak self] granted in
            guard let self = self, granted else {
                self?.errorMessage = "麦克风权限未开启"
                return
            }
            do {
                let session = AVAudioSession.sharedInstance()
                try session.setCategory(.playAndRecord, mode: .default, options: [])
                try session.setActive(true)

                let settings: [String: Any] = [
                    AVFormatIDKey: kAudioFormatMPEG4AAC,
                    AVSampleRateKey: 44100.0,
                    AVNumberOfChannelsKey: 2,
                    AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
                ]

                if FileManager.default.fileExists(atPath: self.sampleFileURL.path) {
                    try FileManager.default.removeItem(at: self.sampleFileURL)
                }

                let recorder = try AVAudioRecorder(url: self.sampleFileURL, settings: settings)
                recorder.isMeteringEnabled = true
                recorder.prepareToRecord()
                self.recorder = recorder
                recorder.record()

                self.startTime = Date()
                self.isRecording = true
                self.sampleDuration = 0
                self.timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
                    guard let start = self.startTime else { return }
                    self.sampleDuration = Date().timeIntervalSince(start)
                }
            } catch {
                self.errorMessage = "录音启动失败：\(error.localizedDescription)"
            }
        }
    }

    func stopRecording() {
        recorder?.stop()
        timer?.invalidate()
        timer = nil
        recorder = nil
        isRecording = false
        sampleURL = FileManager.default.fileExists(atPath: sampleFileURL.path) ? sampleFileURL : nil
    }

    func deleteSample() {
        stopRecording()
        try? FileManager.default.removeItem(at: sampleFileURL)
        sampleURL = nil
        sampleDuration = 0
    }
}
