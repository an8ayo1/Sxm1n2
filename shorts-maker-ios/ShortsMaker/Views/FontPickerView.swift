import SwiftUI

struct FontPickerView: View {
    @Environment(ShortsProject.self) private var project
    @Binding var path: [Step]

    private var sample: String { SampleScript.shortCaption(project.angleText) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                QuestionHeader(title: "자막 글씨체를 골라주세요",
                               subtitle: "같은 문장을 글씨체마다 실제 자막처럼 써봤어요. 영상 분위기에 맞는 걸 골라보세요.")
                ForEach(FontOption.all) { option in
                    let selected = project.fontID == option.id
                    Button { project.fontID = option.id } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            ZStack(alignment: .topTrailing) {
                                LinearGradient(colors: [Color(white: 0.24), Color(white: 0.08)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing)
                                    .frame(height: 110)
                                    .overlay(CaptionText(text: sample, option: option, size: 28).padding(.horizontal, 12))
                                if selected { SelectedBadge() }
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12)
                                .strokeBorder(selected ? Color.accentColor : Color.clear, lineWidth: 3))
                            HStack(alignment: .firstTextBaseline) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(option.name).font(.headline)
                                    Text(option.detail).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(option.fit)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 8).padding(.vertical, 3)
                                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 6))
                            }
                            .padding(.horizontal, 2)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .stepChrome(.font)
        .safeAreaInset(edge: .bottom) {
            BottomButton(title: "다음") { path.append(.style) }
        }
    }
}
