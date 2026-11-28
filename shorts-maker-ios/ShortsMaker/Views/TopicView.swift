import SwiftUI

struct TopicView: View {
    @Environment(ShortsProject.self) private var project
    @Environment(APIClient.self) private var api
    @Binding var path: [Step]
    @State private var showSettings = false
    @FocusState private var focused: Bool

    var body: some View {
        @Bindable var project = project
        List {
            Section {
                TextField("예: 직장인 아침 루틴", text: $project.topic)
                    .focused($focused)
                    .submitLabel(.next)
                    .onSubmit(next)
            } header: {
                QuestionHeader(title: "어떤 주제로 쇼츠를 만들까요?",
                               subtitle: "한두 단어도 괜찮아요. 다음 화면에서 같이 구체화해요.",
                               fromAI: false)
                    .padding(.bottom, 12)
            }

            Section("많이 만드는 주제") {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Presets.chips, id: \.self) { chip in
                            Button(chip) { project.topic = chip }
                                .buttonStyle(.bordered)
                                .buttonBorderShape(.capsule)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .listRowInsets(EdgeInsets(top: 0, leading: 12, bottom: 0, trailing: 12))
                .listRowBackground(Color.clear)
            }

            Section {
                Label(api.isConnected ? "AI 연결됨" : "샘플 모드 (서버 주소를 넣으면 AI가 만들어요)",
                      systemImage: api.isConnected ? "checkmark.seal.fill" : "info.circle")
                    .font(.footnote)
                    .foregroundStyle(api.isConnected ? Color.green : Color.secondary)
                    .listRowBackground(Color.clear)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("숏폼 메이커")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { showSettings = true } label: { Image(systemName: "gearshape") }
                    .accessibilityLabel("설정")
            }
            ToolbarItem(placement: .topBarTrailing) { StepCounter(number: 1) }
        }
        .safeAreaInset(edge: .bottom) {
            BottomButton(title: "다음", enabled: !project.trimmedTopic.isEmpty, action: next)
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
    }

    private func next() {
        guard !project.trimmedTopic.isEmpty else { return }
        focused = false
        path.append(.angle)
    }
}
