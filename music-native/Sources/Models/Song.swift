import Foundation
import AVFoundation

/// 本地歌曲模型。音频本体存 Documents/library/<id>.dat，元数据存 library.json。
struct Song: Identifiable, Codable, Equatable {
    let id: String
    var name: String
    var artist: String
    var duration: Double      // 秒
    var fileName: String      // 音频文件名
    var size: Int64
    var addedAt: Date

    /// 从音频文件读取时长（AVFoundation），失败返回 0。
    static func duration(of url: URL) -> Double {
        let asset = AVAsset(url: url)
        let sec = CMTimeGetSeconds(asset.duration)
        return sec.isFinite ? sec : 0
    }
}
