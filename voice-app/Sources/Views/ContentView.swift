import SwiftUI

struct ContentView: View {
    @StateObject private var recorder = AudioRecorder()
    @StateObject private var player = AudioPlayer()
    @StateObject private var model = PlaceholderVoiceModel()
    @State private var text: String = ""
    @State private var alertMsg: AlertMessage?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    sampleSection
                    textSection
                    actionSection
                }
                .padding()
            }
            .navigationTitle("声音克隆")
            .alert(item: $alertMsg) { msg in
                Alert(title: Text("提示"), message: Text(msg.text), dismissButton: .default(Text("好")))
            }
        }
    }

    // MARK: - 样本录制
    private var sampleSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("1. 录制声音样本（5–10 秒）")
                .font(.headline)

            HStack(spacing: 16) {
                Button {
                    if recorder.isRecording { recorder.stopRecording() }
                    else { recorder.startRecording() }
                } label: {
                    Label(recorder.isRecording ? "停止" : "录制", systemImage: recorder.isRecording ? "stop.circle" : "mic.circle")
                        .font(.title3)
                }

                if let url = recorder.sampleURL {
                    Button { player.play(url: url) } label: {
                        Label("试听样本", systemImage: "play.circle")
                    }
                    Button(role: .destructive) { recorder.deleteSample() } label: {
                        Label("删除", systemImage: "trash")
                    }
                }
            }

            Text("样本时长：\(recorder.sampleDuration, specifier: "%.1f") 秒")
                .foregroundColor(.secondary)

            if let err = recorder.errorMessage {
                Text(err).foregroundColor(.red)
            }
        }
        .padding()
        .background(.ultraThinMaterial)
        .cornerRadius(14)
    }

    // MARK: - 文本输入
    private var textSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("2. 输入要念的文字")
                .font(.headline)
            TextEditor(text: $text)
                .frame(minHeight: 110)
                .padding(8)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(.secondary, lineWidth: 1))
        }
        .padding()
        .background(.ultraThinMaterial)
        .cornerRadius(14)
    }

    // MARK: - 操作
    private var actionSection: some View {
        VStack(spacing: 14) {
            Button {
                synthesize()
            } label: {
                Label("用我的音色念出来", systemImage: "waveform")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(recorder.sampleURL == nil || text.isEmpty)

            // 唱歌翻唱：端侧暂无开源可打包工程，先置灰展示入口。
            Button {
                alertMsg = AlertMessage(text: "端侧唱歌翻唱暂未支持（无开源可打包工程）")
            } label: {
                Label("换成我的音色唱一首歌", systemImage: "music.mic")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .disabled(true)

            Text(model.statusText)
                .font(.footnote)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
        .background(.ultraThinMaterial)
        .cornerRadius(14)
    }

    private func synthesize() {
        guard let url = recorder.sampleURL else {
            alertMsg = AlertMessage(text: "请先录制声音样本")
            return
        }
        Task {
            do {
                let out = try await model.synthesize(text: text, sampleURL: url)
                await MainActor.run { player.play(url: out) }
            } catch {
                await MainActor.run { alertMsg = AlertMessage(text: error.localizedDescription) }
            }
        }
    }
}

struct AlertMessage: Identifiable {
    let id = UUID()
    let text: String
}
