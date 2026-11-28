import Observation
import Foundation
import UIKit

/// 웹앱과 같은 서버(/api/...)를 불러요. AI 키는 서버에만 있고 앱에는 넣지 않아요.
@MainActor
@Observable
final class APIClient {
    struct Status: Decodable {
        var ai = false
        var image = false
        var voice = false   // 서버에 AI 음성 키가 있는지
        var voices: [VoiceChoice] = []   // 고를 수 있는 목소리 목록(없으면 기본 목소리 하나)

        init() {}
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            ai = try c.decodeIfPresent(Bool.self, forKey: .ai) ?? false
            image = try c.decodeIfPresent(Bool.self, forKey: .image) ?? false
            voice = try c.decodeIfPresent(Bool.self, forKey: .voice) ?? false
            voices = try c.decodeIfPresent([VoiceChoice].self, forKey: .voices) ?? []
        }
        enum CodingKeys: String, CodingKey { case ai, image, voice, voices }
    }

    struct VoiceChoice: Decodable, Identifiable, Hashable {
        let id: String
        let name: String
    }

    struct ScriptResult: Decodable {
        struct Scene: Decodable {
            let narration: String
            let caption: String
            let imagePrompt: String
            enum CodingKeys: String, CodingKey { case narration, caption, imagePrompt = "image_prompt" }
        }
        let title: String
        let scenes: [Scene]
    }

    struct APIError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    /// 서버가 실패했을 때 보내는 {"error": "..."} 형식
    struct ServerError: Decodable { let error: String }

    static let serverKey = "serverURL"

    var status = Status()
    var isChecking = false

    var serverURL: String {
        get { UserDefaults.standard.string(forKey: Self.serverKey) ?? "" }
        set { UserDefaults.standard.set(newValue.trimmingCharacters(in: .whitespacesAndNewlines), forKey: Self.serverKey) }
    }

    var isConnected: Bool { status.ai }

    private var baseURL: URL? {
        var s = serverURL
        guard !s.isEmpty else { return nil }
        if !s.hasPrefix("http") { s = "https://" + s }
        while s.hasSuffix("/") { s.removeLast() }
        return URL(string: s)
    }

    func refreshStatus() async {
        isChecking = true
        defer { isChecking = false }
        guard let base = baseURL else { status = Status(); return }
        do {
            var req = URLRequest(url: base.appending(path: "api/health"))
            req.timeoutInterval = 10
            let (data, response) = try await URLSession.shared.data(for: req)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { status = Status(); return }
            status = try JSONDecoder().decode(Status.self, from: data)
        } catch {
            status = Status()
        }
    }

    func angles(topic: String) async throws -> [String] {
        struct R: Decodable { let angles: [String] }
        let r: R = try await post("angles", ["topic": topic])
        return r.angles
    }

    func script(topic: String, angle: String, seconds: Int, scenes: Int, style: String) async throws -> ScriptResult {
        struct Body: Encodable { let topic: String; let angle: String; let seconds: Int; let scenes: Int; let style: String }
        return try await post("script", Body(topic: topic, angle: angle, seconds: seconds, scenes: scenes, style: style), timeout: 90)
    }

    func image(prompt: String, style: String) async throws -> UIImage {
        struct R: Decodable { let image: String }
        let r: R = try await post("image", ["prompt": prompt, "style": style], timeout: 120)
        guard let comma = r.image.firstIndex(of: ","),
              let data = Data(base64Encoded: String(r.image[r.image.index(after: comma)...])),
              let img = UIImage(data: data) else { throw APIError(message: "이미지를 읽지 못했어요.") }
        return img
    }

    /// 대사를 AI 음성(mp3 데이터)으로 받아요.
    func voice(text: String, speed: Double = 1.0, voiceID: String? = nil) async throws -> Data {
        struct Body: Encodable { let text: String; let speed: Double; let voice: String? }
        struct R: Decodable { let audio: String }
        let r: R = try await post("voice", Body(text: text, speed: speed, voice: voiceID), timeout: 40)
        guard let data = Data(base64Encoded: r.audio), !data.isEmpty else { throw APIError(message: "음성을 읽지 못했어요.") }
        return data
    }

    private func post<T: Decodable, B: Encodable>(_ name: String, _ body: B, timeout: TimeInterval = 40) async throws -> T {
        guard let base = baseURL else { throw APIError(message: "서버 주소가 설정되지 않았어요.") }
        var req = URLRequest(url: base.appending(path: "api/\(name)"))
        req.httpMethod = "POST"
        req.timeoutInterval = timeout
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONEncoder().encode(body)
        let (data, response) = try await URLSession.shared.data(for: req)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else {
            let msg = (try? JSONDecoder().decode(ServerError.self, from: data))?.error ?? "요청이 실패했어요 (\(code))"
            throw APIError(message: msg)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }
}
