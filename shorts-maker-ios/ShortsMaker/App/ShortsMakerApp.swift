import SwiftUI

@main
struct ShortsMakerApp: App {
    @State private var project = ShortsProject()
    @State private var api = APIClient()

    init() {
        FontRegistry.registerBundledFonts()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(project)
                .environment(api)
                .task { await api.refreshStatus() }
        }
    }
}

/// 화면 순서. 첫 화면(주제)은 NavigationStack의 루트라서 여기에 없어요.
enum Step: Hashable, CaseIterable {
    case angle, length, font, style, result, video

    var title: String {
        switch self {
        case .angle: "구체화"
        case .length: "분량"
        case .font: "글씨체"
        case .style: "그림체"
        case .result: "대본·장면"
        case .video: "영상"
        }
    }

    /// 1부터 세는 화면 번호 (주제 화면이 1)
    var number: Int { (Step.allCases.firstIndex(of: self) ?? 0) + 2 }
    static let total = 7
}

struct RootView: View {
    @State private var path: [Step] = []

    var body: some View {
        NavigationStack(path: $path) {
            TopicView(path: $path)
                .navigationDestination(for: Step.self) { step in
                    switch step {
                    case .angle: AngleView(path: $path)
                    case .length: LengthView(path: $path)
                    case .font: FontPickerView(path: $path)
                    case .style: StylePickerView(path: $path)
                    case .result: ResultView(path: $path)
                    case .video: VideoView(path: $path)
                    }
                }
        }
    }
}
