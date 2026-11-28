import SwiftUI

struct StylePickerView: View {
    @Environment(ShortsProject.self) private var project
    @Binding var path: [Step]
    @FocusState private var customFocused: Bool

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    private var canContinue: Bool {
        project.styleID != StyleOption.custom || !project.customStyle.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        @Bindable var project = project
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                QuestionHeader(title: "그림체를 골라주세요",
                               subtitle: "같은 장면을 그림체별로 그려봤어요. 원하는 느낌이 없으면 직접 적어주세요.")
                LazyVGrid(columns: columns, alignment: .leading, spacing: 16) {
                    ForEach(StyleOption.all) { style in
                        tile(id: style.id, name: style.name, detail: style.detail) {
                            if let img = StyleOption.sampleImage(styleID: style.id, index: 0) {
                                Image(uiImage: img).resizable().scaledToFill()
                            }
                        }
                    }
                    tile(id: StyleOption.custom, name: "직접 입력", detail: "원하는 느낌을 글로") {
                        VStack(spacing: 4) {
                            Image(systemName: "plus").font(.title)
                            Text("직접 입력").font(.subheadline.weight(.semibold))
                        }
                        .foregroundStyle(.tint)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color(.secondarySystemGroupedBackground))
                        .overlay(RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                            .foregroundStyle(.tertiary))
                    }
                }

                if project.styleID == StyleOption.custom {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("원하는 그림체").font(.footnote).foregroundStyle(.secondary).padding(.leading, 16)
                        TextField("예: 90년대 필름 카메라, 지브리 느낌", text: $project.customStyle)
                            .focused($customFocused)
                            .padding(12)
                            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))
                        Text("AI를 연결하면 적어주신 느낌대로 장면을 그려요.")
                            .font(.footnote).foregroundStyle(.secondary).padding(.leading, 16)
                    }
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .stepChrome(.style)
        .safeAreaInset(edge: .bottom) {
            BottomButton(title: "다음", enabled: canContinue) { path.append(.result) }
        }
    }

    private func tile<Content: View>(id: String, name: String, detail: String, @ViewBuilder content: () -> Content) -> some View {
        let selected = project.styleID == id
        return Button {
            project.styleID = id
            if id == StyleOption.custom { customFocused = true }
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                ZStack(alignment: .topTrailing) {
                    Color.clear
                        .aspectRatio(9 / 16, contentMode: .fit)
                        .overlay(content())
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    if selected { SelectedBadge() }
                }
                .overlay(RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(selected ? Color.accentColor : Color.clear, lineWidth: 3))
                Text(name).font(.subheadline.weight(.semibold)).lineLimit(1)
                Text(detail).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
