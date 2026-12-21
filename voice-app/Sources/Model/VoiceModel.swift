import Foundation
import Combine

/// 语音能力协议。
/// - 念白克隆：第二步接入 MLXAudioTTS（参考样本音色念文字）。
/// - 唱歌翻唱：预留扩展位；当前端侧无开源可打包工程，未实现。
protocol VoiceModelService {
    /// 用参考样本音色，把文字合成成语音。
    func synthesize(text: String, sampleURL: URL) async throws -> URL
    /// 预留：把一段已有的歌声换成克隆音色。
    func cover(songURL: URL, sampleURL: URL) async throws -> URL
}

enum VoiceModelError: LocalizedError {
    case notImplemented
    case missingSample
    case synthesisFailed(String)

    var errorDescription: String? {
        switch self {
        case .notImplemented: return "该功能尚未接入"
        case .missingSample: return "请先录制声音样本"
        case .synthesisFailed(let msg): return "合成失败：\(msg)"
        }
    }
}

/// 第一步占位实现：模型包尚未接入，接口先留好，待编译地基通过后替换为 MLXAudioTTS。
final class PlaceholderVoiceModel: VoiceModelService, ObservableObject {
    @Published var statusText: String = "模型未接入（待编译地基通过后接 MLXAudioTTS）"

    func synthesize(text: String, sampleURL: URL) async throws -> URL {
        throw VoiceModelError.notImplemented
    }

    func cover(songURL: URL, sampleURL: URL) async throws -> URL {
        throw VoiceModelError.notImplemented
    }
}
