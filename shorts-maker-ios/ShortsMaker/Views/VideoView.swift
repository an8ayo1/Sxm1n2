import SwiftUI

/// 장면 이미지를 차례로 넘기며 자막을 입힌 세로 미리보기를 보여줘요.
/// 실제 mp4 파일 만들기와 AI 음성은 다음 단계에서 붙일 예정이에요.
struct VideoView: View {
    @Environment(ShortsProject.self) private var project
    @State private var finishedSteps = 0
    @State private var isPlaying = true
    @State private var playedBefore: TimeInterval = 0   // 일시정지 전까지 흐른 시간
    @State private var playStart = Date()

    private let steps = ["AI 음성 생성", "자막 입히기", "장면 연결과 전환 효과", "9:16 영상으로 내보내기"]
    private let perScene: TimeInterval = 2.6
    private var done: Bool { finishedSteps >= steps.count }

    var body: some View {
        List {
            Section {
                ProgressView(value: Double(finishedSteps), total: Double(steps.count))
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                if done {
                    player
                        .frame(maxWidth: 280)
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                }
            } header: {
                QuestionHeader(title: done ? "영상이 완성됐어요" : "영상을 만들고 있어요",
                               subtitle: done ? "미리보기를 확인해 보세요." : "잠시만 기다려주세요. 자막과 음성, 장면 전환을 입히는 중이에요.",
                               fromAI: false)
                    .padding(.bottom, 12)
            }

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
            } footer: {
                if done { Text("지금은 미리보기만 볼 수 있어요. AI 음성과 영상 파일 저장은 다음 단계에서 붙어요.") }
            }
        }
        .listStyle(.insetGrouped)
        .stepChrome(.video)
        .safeAreaInset(edge: .bottom) {
            BottomButton(title: done ? "사진 앱에 저장" : "만드는 중…", enabled: false) {}
        }
        .task {
            while finishedSteps < steps.count {
                try? await Task.sleep(for: .milliseconds(900))
                withAnimation { finishedSteps += 1 }
            }
            playStart = Date()
        }
    }

    private var player: some View {
        TimelineView(.animation(paused: !isPlaying)) { context in
            let count = max(project.scenes.count, 1)
            let t = currentTime(now: context.date).truncatingRemainder(dividingBy: perScene * Double(count))
            let index = min(Int(t / perScene), count - 1)
            let progress = (t - Double(index) * perScene) / perScene

            ZStack(alignment: .top) {
                Color.black
                if let img = project.displayImage(for: index) {
                    Image(uiImage: img).resizable().scaledToFill()
                        .scaleEffect(1 + progress * 0.08)
                        .opacity(min(1, progress / 0.12))
                }
                VStack {
                    Spacer()
                    if project.scenes.indices.contains(index) {
                        CaptionText(text: project.scenes[index].caption, option: project.font, size: 24)
                            .padding(.horizontal, 12)
                            .padding(.bottom, 90)
                    }
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Rectangle().fill(.white.opacity(0.3))
                        Rectangle().fill(.white).frame(width: geo.size.width * t / (perScene * Double(count)))
                    }
                    .frame(height: 3)
                }
            }
            .aspectRatio(9 / 16, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(alignment: .bottomTrailing) {
                Button {
                    if isPlaying { playedBefore += Date().timeIntervalSince(playStart) } else { playStart = Date() }
                    isPlaying.toggle()
                } label: {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(.black.opacity(0.5), in: Circle())
                }
                .padding(10)
                .accessibilityLabel(isPlaying ? "일시정지" : "재생")
            }
        }
    }

    /// 일시정지했다 다시 재생해도 이어서 흐르도록 경과 시간을 계산해요.
    private func currentTime(now: Date) -> TimeInterval {
        isPlaying ? playedBefore + now.timeIntervalSince(playStart) : playedBefore
    }
}
