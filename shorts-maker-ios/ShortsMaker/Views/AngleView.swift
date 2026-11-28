import SwiftUI

struct AngleView: View {
    @Environment(ShortsProject.self) private var project
    @Environment(APIClient.self) private var api
    @Binding var path: [Step]
    @FocusState private var customFocused: Bool

    private var options: [String]? { project.angleCache[project.trimmedTopic] }

    var body: some View {
        @Bindable var project = project
        List {
            Section {
                if let options {
                    ForEach(options, id: \.self) { option in
                        row(option, selected: !project.useCustomAngle && project.angle == option) {
                            project.useCustomAngle = false
                            project.angle = option
                        }
                    }
                    row("직접 입력", selected: project.useCustomAngle) {
                        project.useCustomAngle = true
                        customFocused = true
                    }
                } else {
                    ForEach(0..<4, id: \.self) { _ in
                        HStack(spacing: 12) {
                            ProgressView()
                            Text("보기를 만드는 중…").foregroundStyle(.tertiary)
                        }
                    }
                }
            } header: {
                VStack(alignment: .leading, spacing: 10) {
                    QuestionHeader(title: "어떤 이야기를 해볼까요?",
                                   subtitle: options == nil
                                       ? "\"\(project.trimmedTopic)\"에 맞는 방향을 AI가 찾고 있어요."
                                       : "\"\(project.trimmedTopic)\" 중에서 방향을 골라주세요. 구체적일수록 대본이 좋아져요.")
                    ErrorBanner()
                }
                .padding(.bottom, 12)
            }

            if project.useCustomAngle {
                Section("원하는 방향") {
                    TextField("예: 아침형 인간이 되는 현실적인 방법", text: $project.customAngle)
                        .focused($customFocused)
                }
            }
        }
        .listStyle(.insetGrouped)
        .stepChrome(.angle)
        .safeAreaInset(edge: .bottom) {
            BottomButton(title: "다음", enabled: project.hasAngle) { path.append(.length) }
        }
        .task(id: project.trimmedTopic) {
            await project.loadAngles(api: api)
            if let opts = options, let a = project.angle, !project.useCustomAngle, !opts.contains(a) {
                project.angle = nil
            }
        }
    }

    private func row(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).foregroundStyle(.primary)
                Spacer()
                if selected {
                    Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(.tint)
                }
            }
            .contentShape(Rectangle())
        }
    }
}
