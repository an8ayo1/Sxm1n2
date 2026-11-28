import AVFoundation
import SwiftUI

struct ResultView: View {
    @Environment(ShortsProject.self) private var project
    @Environment(APIClient.self) private var api
    @Binding var path: [Step]

    var body: some View {
        @Bindable var project = project
        List {
            if project.isWriting || project.scenes.isEmpty {
                Section {
                    ForEach(0..<project.sceneCount, id: \.self) { i in
                        HStack(spacing: 12) {
                            ProgressView()
                            Text("장면 \(i + 1)").foregroundStyle(.tertiary)
                        }
                    }
                } header: {
                    QuestionHeader(title: "대본을 쓰고 있어요",
                                   subtitle: "\(project.sceneCount)개 장면으로 나눠서 쓰는 중이에요. 10~20초 정도 걸려요.",
                                   fromAI: false)
                        .padding(.bottom, 12)
                }
            } else {
                Section {
                    LabeledContent("주제", value: project.angleText)
                    LabeledContent("설정", value: "\(project.seconds)초 · \(project.font.name) · \(project.styleName)")
                } header: {
                    VStack(alignment: .leading, spacing: 10) {
                        QuestionHeader(title: project.title.isEmpty ? "대본과 장면이 준비됐어요" : project.title,
                                       subtitle: "대사를 눌러 바로 고칠 수 있어요. 마음에 들지 않는 장면은 다시 그려보세요.",
                                       fromAI: false)
                        ErrorBanner()
                    }
                    .padding(.bottom, 12)
                }

                if api.status.voices.count > 1 {
                    Section {
                        VoicePicker()
                    } header: {
                        Text("목소리")
                    } footer: {
                        Text("고른 목소리로 모든 장면의 대사를 읽어요.")
                    }
                }

                Section {
                    ForEach($project.scenes) { $scene in
                        let index = project.scenes.firstIndex { $0.id == scene.id } ?? 0
                        SceneRow(scene: $scene, index: index, total: project.scenes.count)
                    }
                } header: {
                    Text("장면 \(project.scenes.count)개")
                } footer: {
                    Text(footerText)
                }
            }
        }
        .listStyle(.insetGrouped)
        .stepChrome(.result)
        .safeAreaInset(edge: .bottom) {
            BottomButton(title: "영상 만들기", enabled: !project.isWriting && !project.scenes.isEmpty) { path.append(.video) }
        }
        .task {
            if project.voiceID == nil { project.voiceID = api.status.voices.first?.id }
            await project.prepareScript(api: api)
            await project.drawMissingImages(api: api)
        }
    }

    private var footerText: String {
        if !api.status.ai { return "서버가 연결되지 않아 샘플 대본과 예시 그림으로 보여줘요." }
        if !api.status.image { return "이미지 AI 키가 없어서 장면은 예시 그림으로 보여줘요." }
        return "장면 이미지는 하나씩 차례로 만들어져요."
    }
}

/// 목소리를 고르고 짧게 들어볼 수 있어요.
private struct VoicePicker: View {
    @Environment(ShortsProject.self) private var project
    @Environment(APIClient.self) private var api
    @State private var player: AVAudioPlayer?
    @State private var loading = false
    @State private var failed = false

    var body: some View {
        @Bindable var project = project
        Picker("목소리", selection: $project.voiceID) {
            ForEach(api.status.voices) { v in Text(v.name).tag(Optional(v.id)) }
        }
        Button {
            Task { await preview() }
        } label: {
            HStack {
                Label("미리듣기", systemImage: "play.circle")
                if loading { Spacer(); ProgressView() }
            }
        }
        .disabled(loading)
        if failed {
            Text("미리듣기를 하지 못했어요. 잠시 뒤 다시 눌러 주세요.").font(.footnote).foregroundStyle(.red)
        }
    }

    private func preview() async {
        loading = true
        failed = false
        defer { loading = false }
        do {
            let data = try await api.voice(text: "안녕하세요. 이 목소리로 영상을 읽어 드릴게요.", speed: 0.95, voiceID: project.voiceID)
            try? AVAudioSession.sharedInstance().setCategory(.playback)
            let p = try AVAudioPlayer(data: data)
            player = p
            p.play()
        } catch {
            failed = true
        }
    }
}

private struct SceneRow: View {
    @Environment(ShortsProject.self) private var project
    @Environment(APIClient.self) private var api
    @Binding var scene: ShortsScene
    let index: Int
    let total: Int

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack(alignment: .topLeading) {
                Color.clear
                    .aspectRatio(9 / 16, contentMode: .fit)
                    .overlay {
                        if let img = project.displayImage(for: index) {
                            Image(uiImage: img).resizable().scaledToFill()
                        } else {
                            Color(.tertiarySystemFill)
                        }
                    }
                    .overlay(alignment: .bottom) {
                        CaptionText(text: scene.caption, option: project.font, size: 13)
                            .padding(.horizontal, 4)
                            .padding(.bottom, 22)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                if scene.isDrawing {
                    ProgressView().tint(.white).padding(6)
                }
            }
            .frame(width: 96)

            VStack(alignment: .leading, spacing: 6) {
                Text("장면 \(index + 1) · 약 \(seconds)초")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
                TextField("대사", text: $scene.narration, axis: .vertical)
                    .lineLimit(3...8)
                    .onChange(of: scene.narration) { _, new in
                        if scene.imagePrompt.isEmpty { scene.caption = SampleScript.shortCaption(new) }
                    }
                Button("다시 그리기") {
                    Task { await project.redraw(sceneID: scene.id, api: api) }
                }
                .font(.subheadline)
                .buttonStyle(.borderless)
                .disabled(!api.status.image || scene.isDrawing || scene.imagePrompt.isEmpty)
            }
        }
        .padding(.vertical, 4)
    }

    private var seconds: String {
        let v = Double(project.seconds) / Double(max(total, 1))
        return v.rounded() == v ? String(Int(v)) : String(format: "%.1f", v)
    }
}
