import AVFoundation
import CoreGraphics
import ImageIO
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct VideoInfo {
    let duration: Double
    let width: CGFloat
    let height: CGFloat
}

enum GifMaker {
    struct Output {
        let url: URL
        let frames: Int
        let width: Int
        let height: Int

        var sizeKB: Int {
            let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
            let bytes = (attrs?[.size] as? Int) ?? 0
            return bytes / 1024
        }
    }

    enum GifError: LocalizedError {
        case shortSelection
        case encodeFailed
        case noFrames

        var errorDescription: String? {
            switch self {
            case .shortSelection: return "选区太短，至少 0.3 秒"
            case .encodeFailed: return "GIF 写入失败"
            case .noFrames: return "这段视频取不到画面"
            }
        }
    }

    static func probe(_ url: URL) async -> VideoInfo? {
        let asset = AVURLAsset(url: url)
        guard let duration = try? await asset.load(.duration) else { return nil }
        var size = CGSize(width: 720, height: 1280)
        if let track = try? await asset.loadTracks(withMediaType: .video).first,
           let natural = try? await track.load(.naturalSize),
           let transform = try? await track.load(.preferredTransform) {
            let applied = natural.applying(transform)
            size = CGSize(width: abs(applied.width), height: abs(applied.height))
        }
        return VideoInfo(duration: duration.seconds, width: size.width, height: size.height)
    }

    static func make(videoURL: URL,
                     start: Double,
                     end: Double,
                     fps: Int,
                     targetWidth: CGFloat,
                     progress: @escaping (Double) -> Void) async throws -> Output {
        let asset = AVURLAsset(url: videoURL)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        generator.maximumSize = CGSize(width: targetWidth, height: targetWidth * 2.2)

        let duration = (try? await asset.load(.duration))?.seconds ?? 0
        let from = max(0, min(start, duration))
        let to = max(from + 0.3, min(end, duration))
        let clampedFps = max(4, min(fps, 24))
        let step = 1.0 / Double(clampedFps)

        var times: [CMTime] = []
        var t = from
        while t <= to + 0.001 && times.count < 160 {
            times.append(CMTime(seconds: t, preferredTimescale: 600))
            t += step
        }
        guard times.count >= 2 else { throw GifError.shortSelection }

        let out = FileManager.default.temporaryDirectory
            .appendingPathComponent("toolbox-\(Int(Date().timeIntervalSince1970)).gif")
        guard let destination = CGImageDestinationCreateWithURL(
            out as CFURL, UTType.gif.identifier as CFString, times.count, nil
        ) else { throw GifError.encodeFailed }

        let gifProperties: [CFString: Any] = [
            kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]
        ]
        CGImageDestinationSetProperties(destination, gifProperties as CFDictionary)

        let frameProperties: [CFString: Any] = [
            kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: step]
        ]

        var width = 0
        var height = 0
        var added = 0
        for (index, time) in times.enumerated() {
            if Task.isCancelled { break }
            let image: CGImage?
            do {
                image = try await generate(generator, at: time)
            } catch {
                image = nil
            }
            if let image {
                if width == 0 {
                    width = image.width
                    height = image.height
                }
                CGImageDestinationAddImage(destination, image, frameProperties as CFDictionary)
                added += 1
            }
            progress(Double(index + 1) / Double(times.count))
        }

        guard added > 0, CGImageDestinationFinalize(destination) else {
            throw GifError.noFrames
        }
        return Output(url: out, frames: added, width: width, height: height)
    }

    private static func generate(_ generator: AVAssetImageGenerator,
                                 at time: CMTime) async throws -> CGImage {
        try await withCheckedThrowingContinuation { continuation in
            generator.generateCGImageAsynchronously(for: time) { image, _, error in
                if let image {
                    continuation.resume(returning: image)
                } else {
                    continuation.resume(throwing: error ?? GifError.noFrames)
                }
            }
        }
    }
}

struct VideoPicker: UIViewControllerRepresentable {
    let onPick: (URL) -> Void

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration(photoLibrary: .shared())
        config.filter = .videos
        config.selectionLimit = 1
        config.preferredAssetRepresentationMode = .current
        let controller = PHPickerViewController(configuration: config)
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        private let onPick: (URL) -> Void

        init(onPick: @escaping (URL) -> Void) {
            self.onPick = onPick
        }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            picker.dismiss(animated: true)
            guard let provider = results.first?.itemProvider,
                  provider.hasItemConformingToTypeIdentifier(UTType.movie.identifier) else { return }
            provider.loadFileRepresentation(forTypeIdentifier: UTType.movie.identifier) { url, _ in
                guard let url else { return }
                let dest = FileManager.default.temporaryDirectory
                    .appendingPathComponent("input-\(UUID().uuidString).mov")
                try? FileManager.default.removeItem(at: dest)
                do {
                    try FileManager.default.copyItem(at: url, to: dest)
                } catch {
                    return
                }
                DispatchQueue.main.async { self.onPick(dest) }
            }
        }
    }
}
