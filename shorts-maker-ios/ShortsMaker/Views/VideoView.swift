import AVKit
import SwiftUI

/// 장면 이미지, 자막, 음성을 합쳐 9:16 mp4 영상을 만들고, 미리 보고, 사진 앱에 저장해요.
/// 모두 아이폰 안에서 처리해요. (음성은 기기에 들어 있는 한국어 음성을 써요.)
struct VideoView: View {
    @Environment(ShortsProject.self) private var project
    @Environment(APIClient.self) private var api
    @Binding var path: [Step]
    @State private var finishedSteps = 0
    @State private var videoURL: URL?
    @State private var player: AVPlayer?
    @State private var errorText: String?
    @State private var saveState = SaveState.idle
    @State private var attempt = 0

    private enum SaveState: Equatable { case idle, saving, saved, failed(String) }

    private let steps = ["음성 만들기", "자막 입히기", "장면 이어붙이기", "9:16 영상으로 내보내기"]
    private var done: Bool { videoURL != nil }

    var body: some View {
        List {
            Section {
                if !done && errorText == nil {
                    ProgressView(value: Double(finishedSteps), total: Double(steps.count))
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                }
                if let player, done {
                    VideoPlayer(player: player)
                        .aspectRatio(9 / 16, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .frame(maxWidth: 280)
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                }
            } header: {
                QuestionHeader(title: headerTitle, subtitle: headerSubtitle, fromAI: false)
                    .padding(.bottom, 12)
            }

            if let errorText {
                Section {
                    Label(errorText, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red)
                    Button("다시 만들기") { attempt += 1 }
                }
            } else if !done {
                Section {
                    ForEach(Array(steps.enumerated()), id: \.offset) { i, name in
                        HStack(spacing: 12) {
                            Group {
                                if i < finishedSteps {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                                } else if i == finishedSteps {
                                    ProgressView()
                                } else {
                                    Image(systemName: "circle").foregroundStyle(.quaternary)
                                }
                            }
                            .frame(width: 22)
                            Text(name).foregroundStyle(i <= finishedSteps ? .primary : .tertiary)
                        }
                    }
                }
            }

            if let url = videoURL {
                Section {
                    ShareLink(item: url) { Label("다른 앱으로 공유", systemImage: "square.and.arrow.up") }
                    Button {
                        player?.pause()
                        project.startOver()
                        path = []
                    } label: {
                        Label("새 영상 만들기", systemImage: "plus.circle")
                    }
                } footer: {
                    if case let .failed(message) = saveState {
                        Text(message).foregroundStyle(.red)
                    } else {
                        Text(api.status.voice ? (project.voiceFellBack ? "AI 음성을 받지 못한 장면은 아이폰 기본 음성으로 대신했어요. 충전 잔액이나 서버 상태를 확인해 주세요." : "음성은 AI 음성이에요.") : "음성은 아이폰에 들어 있는 기본 한국어 음성이에요.")
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .stepChrome(.video)
        .safeAreaInset(edge: .bottom) {
            BottomButton(title: buttonTitle, enabled: done && saveState != .saving && saveState != .saved) {
                Task { await save() }
            }
        }
        .task(id: attempt) { await make() }
        .onDisappear { player?.pause() }
    }

    private var headerTitle: String {
        if errorText != nil { return "영상을 만들지 못했어요" }
        return done ? "영상이 완성됐어요" : "영상을 만들고 있어요"
    }

    private var headerSubtitle: String {
        if errorText != nil { return "아래 이유를 확인하고 다시 시도해 주세요." }
        return done ? "재생해서 확인하고 사진 앱에 저장하세요." : "장면 수에 따라 1분 정도 걸릴 수 있어요. 앱을 켜 둔 채로 기다려 주세요."
    }

    private var buttonTitle: String {
        switch saveState {
        case .saving: "저장하는 중…"
        case .saved: "사진 앱에 저장했어요"
        default: done ? "사진 앱에 저장" : "만드는 중…"
        }
    }

    private func make() async {
        errorText = nil
        videoURL = nil
        player = nil
        finishedSteps = 0
        saveState = .idle
        do {
            let url = try await VideoExporter().export(project: project, api: api) { finishedSteps = $0 }
            try? AVAudioSession.sharedInstance().setCategory(.playback)   // 무음 모드여도 소리가 나요
            let p = AVPlayer(url: url)
            videoURL = url
            player = p
            p.play()
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func save() async {
        guard let url = videoURL else { return }
        saveState = .saving
        do {
            try await VideoExporter.saveToPhotos(url)
            saveState = .saved
        } catch {
            saveState = .failed(error.localizedDescription)
        }
    }
}
