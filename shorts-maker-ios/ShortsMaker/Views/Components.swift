import SwiftUI

/// 화면 위쪽의 큰 질문 제목. AI가 묻는 질문이면 작은 "AI 질문" 표시가 붙어요.
struct QuestionHeader: View {
    let title: String
    var subtitle: String?
    var fromAI = true

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if fromAI {
                Label("AI 질문", systemImage: "sparkles")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tint)
            }
            Text(title)
                .font(.largeTitle.bold())
                .fixedSize(horizontal: false, vertical: true)
            if let subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .textCase(nil)
        .foregroundStyle(.primary)
    }
}

/// 화면 아래에 붙어 있는 파란 버튼
struct BottomButton: View {
    let title: String
    var enabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.roundedRectangle(radius: 14))
        .controlSize(.large)
        .disabled(!enabled)
        .padding(.horizontal)
        .padding(.top, 8)
        .padding(.bottom, 4)
        .background(.bar)
    }
}

/// 실제 쇼츠 자막처럼 테두리나 그림자를 입힌 글씨
struct CaptionText: View {
    let text: String
    let option: FontOption
    var size: CGFloat = 26

    var body: some View {
        let base = Text(text)
            .font(.custom(option.postScriptName, size: size * option.scale))
            .multilineTextAlignment(.center)
            .lineLimit(3)
            .minimumScaleFactor(0.6)
        switch option.effect {
        case let .outline(stroke, fill):
            let w = max(1.5, size / 13)
            ZStack {
                ForEach(0..<8, id: \.self) { i in
                    let a = Double(i) * .pi / 4
                    base.foregroundStyle(stroke).offset(x: cos(a) * w, y: sin(a) * w)
                }
                base.foregroundStyle(fill)
            }
        case let .shadow(fill, shadow, x, y, radius):
            base.foregroundStyle(fill).shadow(color: shadow, radius: radius, x: x, y: y)
        }
    }
}

/// 고른 카드에 붙는 파란 체크 표시
struct SelectedBadge: View {
    var body: some View {
        Image(systemName: "checkmark.circle.fill")
            .font(.title3)
            .symbolRenderingMode(.palette)
            .foregroundStyle(.white, Color.accentColor)
            .padding(6)
    }
}

/// 진행 단계 표시 (예: 3/7)
struct StepCounter: View {
    let number: Int
    var body: some View {
        Text("\(number)/\(Step.total)")
            .font(.subheadline.monospacedDigit())
            .foregroundStyle(.secondary)
    }
}

extension View {
    /// 각 단계 화면에 공통으로 붙이는 제목과 단계 번호
    func stepChrome(_ step: Step) -> some View {
        self
            .navigationTitle(step.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { StepCounter(number: step.number) } }
    }
}

/// 에러가 있으면 한 번 보여주고 지워요.
struct ErrorBanner: View {
    @Environment(ShortsProject.self) private var project

    var body: some View {
        if let message = project.errorMessage {
            Label("AI 응답을 받지 못해서 샘플로 보여줘요. (\(message))", systemImage: "exclamationmark.triangle.fill")
                .font(.footnote)
                .foregroundStyle(.red)
                .task {
                    try? await Task.sleep(for: .seconds(6))
                    project.errorMessage = nil
                }
        }
    }
}
