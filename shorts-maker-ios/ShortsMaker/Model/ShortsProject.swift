import Observation
import SwiftUI
import UIKit

struct ShortsScene: Identifiable {
    let id = UUID()
    var narration: String
    var caption: String
    var imagePrompt: String
    var image: UIImage?
    var isDrawing = false
}

/// 사용자가 고른 내용과 만들어진 대본을 모두 들고 있는 상태예요.
@MainActor
@Observable
final class ShortsProject {
    var topic = "직장인 아침 루틴"
    var angle: String?
    var useCustomAngle = false
    var customAngle = ""
    var seconds = 30
    var sceneCount = 4
    var fontID = "bhs"
    var styleID = "photo"
    var customStyle = ""
    var voiceFellBack = false   // AI 음성을 못 받아 기본 음성으로 대신했는지
    var voiceID: String?   // 고른 AI 목소리(없으면 서버 기본 목소리)

    var angleCache: [String: [String]] = [:]
    var title = ""
    var scenes: [ShortsScene] = []
    var isWriting = false
    var errorMessage: String?
    private var scriptSignature = ""

    /// 새 영상을 만들 때 주제와 대본만 비워요. 분량, 글씨체, 그림체, 목소리는 그대로 둬요.
    func startOver() {
        topic = ""
        angle = nil
        useCustomAngle = false
        customAngle = ""
        title = ""
        scenes = []
        errorMessage = nil
        voiceFellBack = false
        scriptSignature = ""
    }

    var trimmedTopic: String { topic.trimmingCharacters(in: .whitespacesAndNewlines) }

    var angleText: String {
        useCustomAngle ? customAngle.trimmingCharacters(in: .whitespacesAndNewlines) : (angle ?? "")
    }

    var hasAngle: Bool { !angleText.isEmpty }

    var styleText: String {
        if styleID == StyleOption.custom { return customStyle.trimmingCharacters(in: .whitespacesAndNewlines) }
        let s = StyleOption.all.first { $0.id == styleID } ?? StyleOption.all[0]
        return "\(s.name) (\(s.detail))"
    }

    var styleName: String {
        styleID == StyleOption.custom ? customStyle : (StyleOption.all.first { $0.id == styleID }?.name ?? "")
    }

    var font: FontOption { FontOption.find(fontID) }

    private var signature: String { [trimmedTopic, angleText, "\(seconds)", "\(sceneCount)", styleText].joined(separator: "|") }

    // MARK: - 구체화 보기

    func loadAngles(api: APIClient) async {
        let t = trimmedTopic
        guard angleCache[t] == nil else { return }
        if api.status.ai {
            do {
                angleCache[t] = try await api.angles(topic: t)
                return
            } catch {
                errorMessage = error.localizedDescription
            }
        }
        angleCache[t] = Presets.angles(for: t)
    }

    // MARK: - 대본과 장면

    func prepareScript(api: APIClient) async {
        guard !isWriting, scenes.isEmpty || scriptSignature != signature else { return }
        scriptSignature = signature
        scenes = []
        isWriting = true
        defer { isWriting = false }

        if api.status.ai {
            do {
                let result = try await api.script(topic: trimmedTopic, angle: angleText, seconds: seconds, scenes: sceneCount, style: styleText)
                title = result.title
                scenes = result.scenes.map { ShortsScene(narration: $0.narration, caption: $0.caption, imagePrompt: $0.imagePrompt) }
                return
            } catch {
                errorMessage = error.localizedDescription
            }
        }
        title = ""
        scenes = SampleScript.make(topic: trimmedTopic, angle: angleText, count: sceneCount)
    }

    /// 아직 그림이 없는 장면을 하나씩 차례로 그려요.
    func drawMissingImages(api: APIClient) async {
        guard api.status.image else { return }
        for scene in scenes where scene.image == nil && !scene.imagePrompt.isEmpty {
            await redraw(sceneID: scene.id, api: api)
        }
    }

    func redraw(sceneID: UUID, api: APIClient) async {
        guard api.status.image, let i = scenes.firstIndex(where: { $0.id == sceneID }) else { return }
        scenes[i].isDrawing = true
        let prompt = scenes[i].imagePrompt
        do {
            let image = try await api.image(prompt: prompt, style: styleText)
            if let j = scenes.firstIndex(where: { $0.id == sceneID }) { scenes[j].image = image }
        } catch {
            errorMessage = error.localizedDescription
        }
        if let j = scenes.firstIndex(where: { $0.id == sceneID }) { scenes[j].isDrawing = false }
    }

    func displayImage(for index: Int) -> UIImage? {
        if scenes.indices.contains(index), let img = scenes[index].image { return img }
        return StyleOption.sampleImage(styleID: styleID, index: index)
    }
}

enum SampleScript {
    static func make(topic: String, angle: String, count: Int) -> [ShortsScene] {
        let middles = [
            "첫 번째, 거창하게 시작하지 마세요. 가장 작은 행동 하나면 충분해요.",
            "두 번째, 매일 같은 시간에 하세요. 습관은 시간에 붙어요.",
            "세 번째, 기록하세요. 눈에 보이면 계속하게 돼요.",
            "네 번째, 실패한 날은 그냥 넘기세요. 다음 날 다시 하면 돼요.",
            "다섯 번째, 함께할 사람을 만드세요. 혼자보다 오래 가요.",
            "여섯 번째, 전날 밤에 미리 준비해두세요.",
            "일곱 번째, 작은 보상을 정해두세요.",
            "마지막으로, 한 달 뒤의 나를 떠올려보세요.",
        ]
        var lines = ["\(angle), 아직도 모르세요? 30초만 투자하세요."]
        lines += middles.prefix(max(count - 2, 0))
        lines.append("\(topic), 오늘부터 하나만 해보세요. 도움 됐다면 구독!")
        return lines.map { ShortsScene(narration: $0, caption: shortCaption($0), imagePrompt: "") }
    }

    static func shortCaption(_ line: String) -> String {
        let first = line.split(whereSeparator: { ".,?!".contains($0) }).first.map(String.init) ?? line
        return first.count > 16 ? String(first.prefix(15)) + "…" : first
    }
}
