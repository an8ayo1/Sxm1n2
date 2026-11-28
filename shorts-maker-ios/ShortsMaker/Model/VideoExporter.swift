import AVFoundation
import Photos
import SwiftUI
import UIKit

/// 영상 한 장면을 만들 재료예요. 이미지, 자막 겹침 그림, 길이, 음성 파일.
struct ExportScene: @unchecked Sendable {
    let image: CGImage
    let overlay: CGImage?
    let duration: Double
    let audioURL: URL?
}

enum ExportError: LocalizedError {
    case noScenes
    case failed(String)

    var errorDescription: String? {
        switch self {
        case .noScenes: "영상으로 만들 장면이 없어요."
        case let .failed(message): message
        }
    }
}

/// 장면 이미지 + 자막 + 음성(기기 안의 한국어 음성)을 합쳐 9:16 mp4 파일을 만들어요.
/// 키나 서버가 필요 없어요. 모두 아이폰 안에서 처리해요.
@MainActor
final class VideoExporter {
    static let width = 1080
    static let height = 1920
    static let fps = 30

    private let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("shorts-\(UUID().uuidString)", isDirectory: true)

    /// onPhase(n): n단계가 끝났다는 신호 (1 음성, 2 자막, 3 장면 이어붙이기, 4 내보내기)
    func export(project: ShortsProject, api: APIClient, onPhase: @escaping @MainActor (Int) -> Void) async throws -> URL {
        guard !project.scenes.isEmpty else { throw ExportError.noScenes }
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

        // 1. 음성
        var audio: [(URL, Double)?] = []
        project.voiceFellBack = false
        for (i, scene) in project.scenes.enumerated() {
            // 서버에 AI 음성이 있으면 그걸 쓰고, 실패하면 아이폰 기본 음성으로 대신해요.
            if api.status.voice, let ai = await aiVoice(scene.narration, index: i, api: api, voiceID: project.voiceID) {
                audio.append(ai)
            } else {
                if api.status.voice { project.voiceFellBack = true }
                let url = tempDir.appendingPathComponent("voice\(i).caf")
                audio.append(await synthesize(scene.narration, to: url))
            }
        }
        onPhase(1)

        // 2. 자막 겹침 그림
        var overlays: [CGImage?] = []
        for scene in project.scenes { overlays.append(overlay(caption: scene.caption, option: project.font)) }
        onPhase(2)

        // 3. 장면 재료 모으기 + 프레임 그리기
        // 고른 영상 길이에 가깝게 맞춰요. 음성이 짧으면 장면을 조금 더 보여줘요.
        let planned = Double(project.seconds) / Double(max(project.scenes.count, 1))
        var parts: [ExportScene] = []
        for (i, _) in project.scenes.enumerated() {
            guard let cg = project.displayImage(for: i)?.cgImage else { continue }
            let spoken = audio[i]?.1 ?? 0
            parts.append(ExportScene(image: cg, overlay: overlays[i],
                                     duration: max(spoken + 0.5, 2.2, planned * 0.85),
                                     audioURL: audio[i]?.0))
        }
        guard !parts.isEmpty else { throw ExportError.noScenes }
        let silentURL = tempDir.appendingPathComponent("video.mp4")
        try await Self.writeVideo(scenes: parts, to: silentURL)
        onPhase(3)

        // 4. 음성을 얹어 최종 mp4로 내보내기
        let finalURL = tempDir.appendingPathComponent("숏폼.mp4")
        try await Self.mux(videoURL: silentURL, scenes: parts, to: finalURL)
        onPhase(4)
        return finalURL
    }

    // MARK: - 음성

    private static func koreanVoice() -> AVSpeechSynthesisVoice? {
        AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language == "ko-KR" }
            .max { $0.quality.rawValue < $1.quality.rawValue }
            ?? AVSpeechSynthesisVoice(language: "ko-KR")
    }

    /// 서버의 AI 음성(Google)으로 대사를 읽은 mp3 파일과 길이(초)를 받아요. 실패하면 nil.
    private func aiVoice(_ text: String, index: Int, api: APIClient, voiceID: String?) async -> (URL, Double)? {
        do {
            let data = try await api.voice(text: text, speed: 0.95, voiceID: voiceID)
            let url = tempDir.appendingPathComponent("voice\(index).mp3")
            try data.write(to: url)
            let seconds = try await AVURLAsset(url: url).load(.duration).seconds
            return seconds > 0.2 ? (url, seconds) : nil
        } catch {
            return nil
        }
    }

    /// 대사를 읽은 음성 파일을 만들고 길이(초)를 돌려줘요. 실패하면 nil이라 그 장면은 무음이에요.
    private func synthesize(_ text: String, to url: URL) async -> (URL, Double)? {
        let synth = AVSpeechSynthesizer()
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = Self.koreanVoice()
        utterance.rate = 0.45   // 기본(0.5)보다 살짝 천천히 읽어요
        let box = SynthBox()
        let seconds: Double? = await withCheckedContinuation { cont in
            box.finish = { value in cont.resume(returning: value) }
            synth.write(utterance) { buffer in
                guard let pcm = buffer as? AVAudioPCMBuffer else { return }
                if pcm.frameLength == 0 {
                    box.complete(url: url)
                    return
                }
                box.append(pcm, to: url)
            }
            // 혹시 끝 신호가 안 오면 30초 뒤에 포기해요.
            DispatchQueue.global().asyncAfter(deadline: .now() + 30) { box.complete(url: url) }
        }
        withExtendedLifetime(synth) {}
        guard let seconds, seconds > 0.2 else { return nil }
        return (url, seconds)
    }

    // MARK: - 자막

    /// 자막만 담은 투명한 1080×1920 그림이에요. 미리보기와 같은 모양으로 그려요.
    private func overlay(caption: String, option: FontOption) -> CGImage? {
        let w: CGFloat = 280
        let view = ZStack(alignment: .bottom) {
            Color.clear
            CaptionText(text: caption, option: option, size: 24)
                .padding(.horizontal, 12)
                .padding(.bottom, 90)
        }
        .frame(width: w, height: w * 16 / 9)
        let renderer = ImageRenderer(content: view)
        renderer.scale = CGFloat(Self.width) / w
        renderer.isOpaque = false
        return renderer.cgImage
    }

    // MARK: - 영상 프레임

    nonisolated private static func writeVideo(scenes: [ExportScene], to url: URL) async throws {
        try? FileManager.default.removeItem(at: url)
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 8_000_000],
        ])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height,
        ])
        writer.add(input)
        guard writer.startWriting() else { throw ExportError.failed("영상 파일을 열지 못했어요. (\(writer.error?.localizedDescription ?? "알 수 없음"))") }
        writer.startSession(atSourceTime: .zero)

        let full = CGRect(x: 0, y: 0, width: width, height: height)
        var frameIndex = 0
        for scene in scenes {
            let frames = max(Int((scene.duration * Double(fps)).rounded()), 1)
            let iw = CGFloat(scene.image.width), ih = CGFloat(scene.image.height)
            let fill = max(CGFloat(width) / iw, CGFloat(height) / ih)
            for f in 0..<frames {
                while !input.isReadyForMoreMediaData { try await Task.sleep(nanoseconds: 5_000_000) }
                guard let pool = adaptor.pixelBufferPool else { throw ExportError.failed("영상 버퍼를 만들지 못했어요.") }
                var buffer: CVPixelBuffer?
                CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer)
                guard let pb = buffer else { throw ExportError.failed("영상 버퍼를 만들지 못했어요.") }
                CVPixelBufferLockBaseAddress(pb, [])
                defer { CVPixelBufferUnlockBaseAddress(pb, []) }
                guard let ctx = CGContext(
                    data: CVPixelBufferGetBaseAddress(pb), width: width, height: height, bitsPerComponent: 8,
                    bytesPerRow: CVPixelBufferGetBytesPerRow(pb), space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
                ) else { throw ExportError.failed("그림을 그릴 수 없어요.") }

                ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
                ctx.fill(full)
                let p = Double(f) / Double(frames)
                let scale = fill * (1 + 0.08 * p)   // 천천히 다가가는 효과
                let dw = iw * scale, dh = ih * scale
                ctx.setAlpha(min(1, CGFloat(f) / CGFloat(fps) / 0.3))   // 장면 시작 0.3초 동안 서서히 나타나요
                ctx.draw(scene.image, in: CGRect(x: (CGFloat(width) - dw) / 2, y: (CGFloat(height) - dh) / 2, width: dw, height: dh))
                ctx.setAlpha(1)
                if let overlay = scene.overlay { ctx.draw(overlay, in: full) }

                adaptor.append(pb, withPresentationTime: CMTime(value: Int64(frameIndex), timescale: Int32(fps)))
                frameIndex += 1
            }
        }
        input.markAsFinished()
        await writer.finishWriting()
        guard writer.status == .completed else {
            throw ExportError.failed("영상 파일을 저장하지 못했어요. (\(writer.error?.localizedDescription ?? "알 수 없음"))")
        }
    }

    // MARK: - 음성 얹기

    nonisolated private static func mux(videoURL: URL, scenes: [ExportScene], to out: URL) async throws {
        let comp = AVMutableComposition()
        let videoAsset = AVURLAsset(url: videoURL)
        guard let sourceVideo = try await videoAsset.loadTracks(withMediaType: .video).first,
              let videoTrack = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)
        else { throw ExportError.failed("영상 트랙을 읽지 못했어요.") }
        let videoDuration = try await videoAsset.load(.duration)
        try videoTrack.insertTimeRange(CMTimeRange(start: .zero, duration: videoDuration), of: sourceVideo, at: .zero)

        if let audioTrack = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
            var start = 0.0
            for scene in scenes {
                if let url = scene.audioURL {
                    let asset = AVURLAsset(url: url)
                    if let source = try await asset.loadTracks(withMediaType: .audio).first {
                        let d = try await asset.load(.duration)
                        try audioTrack.insertTimeRange(CMTimeRange(start: .zero, duration: d), of: source,
                                                       at: CMTime(seconds: start + 0.15, preferredTimescale: 600))
                    }
                }
                start += scene.duration
            }
        }

        try? FileManager.default.removeItem(at: out)
        guard let session = AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetHighestQuality) else {
            throw ExportError.failed("영상을 내보낼 준비를 하지 못했어요.")
        }
        session.outputURL = out
        session.outputFileType = .mp4
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            session.exportAsynchronously { cont.resume() }
        }
        guard session.status == .completed else {
            throw ExportError.failed("영상을 내보내지 못했어요. (\(session.error?.localizedDescription ?? "알 수 없음"))")
        }
    }

    // MARK: - 사진 앱에 저장

    static func saveToPhotos(_ url: URL) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            throw ExportError.failed("사진 앱에 저장하려면 설정에서 사진 추가 권한을 허용해 주세요.")
        }
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
        }
    }
}

/// 음성 만들기 콜백(여러 스레드)에서 쓰는 작은 도우미. 파일에 쓰고, 한 번만 끝났다고 알려줘요.
private final class SynthBox: @unchecked Sendable {
    private let lock = NSLock()
    private var file: AVAudioFile?
    private var done = false
    var finish: ((Double?) -> Void)?

    func append(_ pcm: AVAudioPCMBuffer, to url: URL) {
        lock.lock(); defer { lock.unlock() }
        if file == nil { file = try? AVAudioFile(forWriting: url, settings: pcm.format.settings) }
        try? file?.write(from: pcm)
    }

    func complete(url: URL) {
        lock.lock()
        if done { lock.unlock(); return }
        done = true
        var seconds: Double?
        if let file { seconds = Double(file.length) / file.processingFormat.sampleRate }
        file = nil
        lock.unlock()
        finish?(seconds)
    }
}
