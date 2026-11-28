import SwiftUI
import UIKit

/// 자막 글씨체 하나. 미리보기에 쓰는 테두리·그림자 효과도 같이 가지고 있어요.
struct FontOption: Identifiable {
    enum Effect {
        case outline(stroke: Color, fill: Color)
        case shadow(fill: Color, shadow: Color, x: CGFloat, y: CGFloat, radius: CGFloat)
    }

    let id: String
    let name: String
    let detail: String
    let fit: String
    let postScriptName: String
    var scale: CGFloat = 1
    let effect: Effect

    static let all: [FontOption] = [
        FontOption(id: "bhs", name: "블랙 한 산스", detail: "아주 굵고 각진 고딕", fit: "정보 · 뉴스 · 꿀팁",
                   postScriptName: "BlackHanSans-Regular", effect: .outline(stroke: .black, fill: .white)),
        FontOption(id: "jua", name: "주아체", detail: "동글동글 귀여운 글씨", fit: "일상 · 먹방 · 반려동물",
                   postScriptName: "Jua-Regular", effect: .outline(stroke: Color(red: 1, green: 0.42, blue: 0.6), fill: .white)),
        FontOption(id: "batang", name: "고운 바탕", detail: "획 끝이 살아있는 명조", fit: "감성 · 명언 · 책 소개",
                   postScriptName: "GowunBatang-Bold", effect: .shadow(fill: .white, shadow: .black.opacity(0.6), x: 0, y: 1, radius: 6)),
        FontOption(id: "brush", name: "나눔 붓글씨", detail: "먹으로 쓴 붓글씨", fit: "동기부여 · 역사 · 사극",
                   postScriptName: "NanumBrush", scale: 1.35, effect: .shadow(fill: .white, shadow: .black.opacity(0.7), x: 0, y: 2, radius: 5)),
        FontOption(id: "gaegu", name: "개구체", detail: "삐뚤빼뚤 손글씨", fit: "브이로그 · 일기 · 육아",
                   postScriptName: "Gaegu-Bold", scale: 1.1, effect: .shadow(fill: Color(red: 1, green: 0.88, blue: 0.4), shadow: .black.opacity(0.6), x: 0, y: 2, radius: 3)),
        FontOption(id: "yeon", name: "연성체", detail: "옛날 간판 같은 레트로", fit: "옛날 이야기 · 밈 · 예능",
                   postScriptName: "YeonSung-Regular", scale: 1.1, effect: .shadow(fill: Color(red: 1, green: 0.7, blue: 0.28), shadow: Color(red: 0.36, green: 0.1, blue: 0), x: 3, y: 3, radius: 0)),
    ]

    static func find(_ id: String) -> FontOption { all.first { $0.id == id } ?? all[0] }
}

/// 그림체 하나. 예시 그림은 앱에 넣어둔 jpg를 써요 (style_<id>_<번호>.jpg).
struct StyleOption: Identifiable {
    let id: String
    let name: String
    let detail: String

    static let custom = "__custom"

    static let all: [StyleOption] = [
        StyleOption(id: "photo", name: "실사 사진", detail: "실제로 찍은 것 같은 사진"),
        StyleOption(id: "cine", name: "시네마틱", detail: "영화 같은 색보정"),
        StyleOption(id: "flat", name: "애니메이션풍", detail: "선명한 색, 굵은 외곽선"),
        StyleOption(id: "clay", name: "3D 클레이", detail: "말랑한 입체감"),
        StyleOption(id: "line", name: "라인 드로잉", detail: "흑백 펜 스케치"),
    ]

    /// 예시 그림. 직접 입력한 그림체는 실사 예시로 대신 보여줘요.
    static func sampleImage(styleID: String, index: Int) -> UIImage? {
        let id = all.contains { $0.id == styleID } ? styleID : "photo"
        guard let path = Bundle.main.path(forResource: "style_\(id)_\(index % 6)", ofType: "jpg") else { return nil }
        return UIImage(contentsOfFile: path)
    }
}

struct LengthOption: Identifiable {
    let seconds: Int
    let defaultScenes: Int
    let detail: String
    var id: Int { seconds }

    static let all: [LengthOption] = [
        LengthOption(seconds: 15, defaultScenes: 3, detail: "한 가지 포인트"),
        LengthOption(seconds: 30, defaultScenes: 4, detail: "정보형 기본"),
        LengthOption(seconds: 45, defaultScenes: 5, detail: "스토리 있는 팁"),
        LengthOption(seconds: 60, defaultScenes: 6, detail: "깊이 있는 설명"),
    ]

    static func find(_ seconds: Int) -> LengthOption { all.first { $0.seconds == seconds } ?? all[1] }
}

enum Presets {
    static let topics: [String: [String]] = [
        "직장인 아침 루틴": ["출근 전 10분이면 끝나는 루틴", "아침잠 많은 사람을 위한 기상 꿀팁", "일 잘하는 사람들의 아침 공통점", "돈 안 드는 아침 습관 3가지"],
        "자취 요리": ["5분 컷 전자레인지 요리", "편의점 재료로 만드는 한 끼", "만 원으로 일주일 식단", "설거지 거의 없는 요리"],
        "재테크 기초": ["사회초년생 첫 통장 쪼개기", "적금과 예금, 뭐가 다를까", "소액으로 시작하는 투자 입문", "돈이 새는 습관 고치기"],
    ]
    static let chips = ["직장인 아침 루틴", "자취 요리", "재테크 기초", "반려견 훈련", "여행 꿀팁"]

    static func angles(for topic: String) -> [String] {
        topics[topic] ?? ["\(topic) 입문자를 위한 핵심 3가지", "\(topic), 사람들이 잘 모르는 사실", "\(topic) 하다가 실패한 이야기", "1분 만에 정리하는 \(topic)"]
    }
}
