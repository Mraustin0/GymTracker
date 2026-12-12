import ImageIO
import SwiftUI

/// Minimal animated-GIF renderer. Decodes frames with ImageIO (scaled down and
/// off-main to keep the watchdog happy), cycles them with `TimelineView`
/// using each frame's own delay. No third-party deps.
///
/// Used only by `ExerciseHistoryView` — the drill-in reward. Thumbnail tiles
/// stay on SF Symbols for scroll perf.
struct AnimatedGIFView: View {
    let urlString: String?
    let size: CGFloat

    @State private var animation: GIFAnimation?
    @State private var loading = false

    var body: some View {
        content
            .frame(width: size, height: size)
            .background(AppColors.surfaceHigh)
            .clipShape(.rect(cornerRadius: size / 16))
            .task(id: urlString) { await load() }
    }

    @ViewBuilder
    private var content: some View {
        if let animation {
            TimelineView(.animation(minimumInterval: 1.0 / 24, paused: false)) { timeline in
                let frame = animation.frame(at: timeline.date)
                Image(frame, scale: 1, label: Text(""))
                    .resizable()
                    .scaledToFill()
            }
        } else if loading {
            ProgressView().tint(AppColors.muted)
        } else {
            Image(systemName: "dumbbell.fill")
                .font(.system(size: size * 0.35))
                .foregroundStyle(AppColors.muted)
        }
    }

    private func load() async {
        animation = nil
        guard let urlString, let url = URL(string: urlString) else { return }
        loading = true
        defer { loading = false }
        guard let (data, _) = try? await URLSession.shared.data(from: url) else { return }
        let maxPixel = Double(size) * 2.5
        let decoded = await Task.detached(priority: .userInitiated) {
            GIFAnimation(data: data, maxPixel: maxPixel)
        }.value
        guard !Task.isCancelled else { return }
        animation = decoded
    }
}

/// Decoded GIF: ordered frames + per-frame delays. Frames come out of ImageIO
/// at a bounded pixel size so a chunky clip doesn't balloon into memory.
nonisolated struct GIFAnimation: @unchecked Sendable {
    let frames: [CGImage]
    let delays: [TimeInterval]
    let totalDuration: TimeInterval

    init?(data: Data, maxPixel: Double = 300) {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let count = CGImageSourceGetCount(source)
        guard count > 0 else { return nil }

        let thumbOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]

        var frames: [CGImage] = []
        var delays: [TimeInterval] = []

        for i in 0..<count {
            guard let frame = CGImageSourceCreateThumbnailAtIndex(
                source, i, thumbOptions as CFDictionary
            ) else { continue }
            frames.append(frame)

            var delay: TimeInterval = 0.1
            if let properties = CGImageSourceCopyPropertiesAtIndex(source, i, nil) as? [CFString: Any],
               let gifProps = properties[kCGImagePropertyGIFDictionary] as? [CFString: Any] {
                if let unclamped = gifProps[kCGImagePropertyGIFUnclampedDelayTime] as? Double, unclamped > 0 {
                    delay = unclamped
                } else if let clamped = gifProps[kCGImagePropertyGIFDelayTime] as? Double, clamped > 0 {
                    delay = clamped
                }
            }
            delays.append(max(0.02, delay))
        }

        guard !frames.isEmpty else { return nil }
        self.frames = frames
        self.delays = delays
        self.totalDuration = delays.reduce(0, +)
    }

    func frame(at date: Date) -> CGImage {
        if totalDuration == 0 { return frames[0] }
        let elapsed = date.timeIntervalSinceReferenceDate
            .truncatingRemainder(dividingBy: totalDuration)
        var cumulative: TimeInterval = 0
        for (i, delay) in delays.enumerated() {
            cumulative += delay
            if elapsed < cumulative { return frames[i] }
        }
        return frames.last ?? frames[0]
    }
}
