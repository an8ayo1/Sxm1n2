import SwiftUI

struct LengthView: View {
    @Environment(ShortsProject.self) private var project
    @Binding var path: [Step]

    var body: some View {
        @Bindable var project = project
        let length = LengthOption.find(project.seconds)
        List {
            Section {
                Picker("길이", selection: $project.seconds) {
                    ForEach(LengthOption.all) { Text("\($0.seconds)초").tag($0.seconds) }
                }
                .pickerStyle(.segmented)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            } header: {
                QuestionHeader(title: "영상 길이는 어느 정도가 좋을까요?",
                               subtitle: "팁을 알려주는 영상은 30초가 가장 많이 쓰여요. 장면 수는 직접 바꿀 수 있어요.")
                    .padding(.bottom, 12)
            } footer: {
                HStack(spacing: 6) {
                    Text(length.detail)
                    if length.seconds == 30 {
                        Text("AI 추천")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Color.accentColor.opacity(0.15), in: RoundedRectangle(cornerRadius: 5))
                            .foregroundStyle(.tint)
                    }
                }
            }

            Section {
                Stepper(value: $project.sceneCount, in: 2...10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("장면 수  \(project.sceneCount)개")
                        Text("장면당 약 \(perScene(length.seconds, project.sceneCount))초")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                LabeledContent("대본 분량", value: "약 \(project.seconds * 7)자")
            } footer: {
                Text("장면이 많을수록 화면이 빨리 바뀌어서 속도감이 생겨요.")
            }
        }
        .listStyle(.insetGrouped)
        .stepChrome(.length)
        .onChange(of: project.seconds) { _, new in
            project.sceneCount = LengthOption.find(new).defaultScenes
        }
        .safeAreaInset(edge: .bottom) {
            BottomButton(title: "다음") { path.append(.font) }
        }
    }

    private func perScene(_ seconds: Int, _ count: Int) -> String {
        let v = Double(seconds) / Double(max(count, 1))
        return v.rounded() == v ? String(Int(v)) : String(format: "%.1f", v)
    }
}
