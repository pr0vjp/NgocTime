import Foundation
import AVFoundation
import UIKit
import QuartzCore

/// Đóng dấu NgọcTime trực tiếp lên video MP4 bằng AVVideoCompositionCoreAnimationTool (hỗ trợ đồng hồ nhảy từng giây).
enum VideoWatermarkCompositor {

    enum CompositorError: LocalizedError {
        case missingVideoTrack
        case exportSessionFailed(String)

        var errorDescription: String? {
            switch self {
            case .missingVideoTrack:
                return "Không tìm thấy luồng hình ảnh trong tệp video."
            case .exportSessionFailed(let msg):
                return msg
            }
        }
    }

    static func stampVideo(
        inputURL: URL,
        startDate: Date,
        baseData: StampData,
        config: WatermarkConfig
    ) async throws -> URL {
        let asset = AVURLAsset(url: inputURL)
        let videoTracks = try await asset.loadTracks(withMediaType: .video)
        guard let sourceVideoTrack = videoTracks.first else {
            throw CompositorError.missingVideoTrack
        }

        let naturalSize = try await sourceVideoTrack.load(.naturalSize)
        let preferredTransform = try await sourceVideoTrack.load(.preferredTransform)
        let duration = try await asset.load(.duration)
        let durationSeconds = max(0.5, CMTimeGetSeconds(duration))

        let composition = AVMutableComposition()
        guard let compVideoTrack = composition.addMutableTrack(
            withMediaType: .video,
            preferredTrackID: kCMPersistentTrackID_Invalid
        ) else {
            throw CompositorError.exportSessionFailed("Không tạo được track video.")
        }

        let timeRange = CMTimeRange(start: .zero, duration: duration)
        try compVideoTrack.insertTimeRange(timeRange, of: sourceVideoTrack, at: .zero)

        // Thêm track âm thanh nếu có (an toàn khi người dùng tắt quyền micro).
        let audioTracks = try await asset.loadTracks(withMediaType: .audio)
        if let sourceAudioTrack = audioTracks.first,
           let compAudioTrack = composition.addMutableTrack(
            withMediaType: .audio,
            preferredTrackID: kCMPersistentTrackID_Invalid
           ) {
            try? compAudioTrack.insertTimeRange(timeRange, of: sourceAudioTrack, at: .zero)
        }

        // Tính kích thước render đúng sau khi áp preferredTransform (hỗ trợ video quay dọc 90°/270°).
        let transformedRect = CGRect(origin: .zero, size: naturalSize).applying(preferredTransform)
        let renderSize = CGSize(width: abs(transformedRect.width), height: abs(transformedRect.height))

        let normalizedTransform = CGAffineTransform(
            translationX: -transformedRect.origin.x,
            y: -transformedRect.origin.y
        )
        let finalTransform = preferredTransform.concatenating(normalizedTransform)

        let videoComposition = AVMutableVideoComposition()
        videoComposition.renderSize = renderSize
        videoComposition.frameDuration = CMTime(value: 1, timescale: 30)

        let instruction = AVMutableVideoCompositionInstruction()
        instruction.timeRange = timeRange
        let layerInstruction = AVMutableVideoCompositionLayerInstruction(assetTrack: compVideoTrack)
        layerInstruction.setTransform(finalTransform, at: .zero)
        instruction.layerInstructions = [layerInstruction]
        videoComposition.instructions = [instruction]

        // Chuẩn bị overlay CALayer (tọa độ gốc ở dưới-trái trong AVVideoCompositionCoreAnimationTool).
        let minSide = min(renderSize.width, renderSize.height)
        let targetCardWidth = min(max(200, minSide * 0.64 * CGFloat(config.scale)), renderSize.width * 0.9)

        let firstImage = WatermarkRenderer.renderWatermarkCard(
            data: baseData,
            config: config,
            targetCardWidth: targetCardWidth,
            renderScale: 1.0
        )

        let cardSize = firstImage.size
        let margin = max(14, minSide * 0.032)
        let overlayOrigin = coreAnimationOrigin(
            cardSize: cardSize,
            canvasSize: renderSize,
            position: config.position,
            margin: margin
        )

        let parentLayer = CALayer()
        parentLayer.frame = CGRect(origin: .zero, size: renderSize)
        parentLayer.isGeometryFlipped = false

        let videoLayer = CALayer()
        videoLayer.frame = CGRect(origin: .zero, size: renderSize)
        parentLayer.addSublayer(videoLayer)

        let watermarkLayer = CALayer()
        watermarkLayer.frame = CGRect(origin: overlayOrigin, size: cardSize)
        watermarkLayer.contents = firstImage.cgImage
        watermarkLayer.contentsGravity = .resizeAspect

        // Nếu bật đồng hồ giây & video <= 90 giây & thời gian có nhảy tiếp -> tạo animation từng giây.
        let shouldAnimateSeconds = config.showTime && config.showSeconds &&
            (!config.useManualTime || config.manualTimeTicksForward) &&
            durationSeconds <= 90.0

        if shouldAnimateSeconds {
            let totalWholeSeconds = max(1, Int(ceil(durationSeconds)))
            var keyImages: [CGImage] = []
            var keyTimes: [NSNumber] = []
            keyImages.reserveCapacity(totalWholeSeconds + 1)
            keyTimes.reserveCapacity(totalWholeSeconds + 1)

            for sec in 0..<totalWholeSeconds {
                var tickData = baseData
                tickData.date = startDate.addingTimeInterval(TimeInterval(sec))
                let frameImg = WatermarkRenderer.renderWatermarkCard(
                    data: tickData,
                    config: config,
                    targetCardWidth: targetCardWidth,
                    renderScale: 1.0
                )
                if let cg = frameImg.cgImage {
                    keyImages.append(cg)
                    let t = min(1.0, Double(sec) / durationSeconds)
                    keyTimes.append(NSNumber(value: t))
                }
            }

            if keyImages.count > 1 {
                let anim = CAKeyframeAnimation(keyPath: "contents")
                anim.values = keyImages
                anim.keyTimes = keyTimes
                anim.calculationMode = .discrete
                anim.beginTime = AVCoreAnimationBeginTimeAtZero
                anim.duration = durationSeconds
                anim.isRemovedOnCompletion = false
                anim.fillMode = .forwards
                watermarkLayer.add(anim, forKey: "tickClock")
            }
        }

        parentLayer.addSublayer(watermarkLayer)

        // Vẽ thêm tem / con dấu kiểm định ở góc đối diện (nếu bật)
        let stickerSize = max(72, minSide * 0.16 * CGFloat(config.scale))
        if let stickerImg = WatermarkRenderer.renderStickerStamp(
            sticker: config.sticker,
            customText: config.customStickerText,
            date: startDate,
            targetSize: stickerSize,
            renderScale: 1.0
        ), let stickerCG = stickerImg.cgImage {
            let stickerPosition: WatermarkPosition
            switch config.position {
            case .bottomLeft: stickerPosition = .topRight
            case .bottomRight: stickerPosition = .topLeft
            case .topLeft: stickerPosition = .bottomRight
            case .topRight: stickerPosition = .bottomLeft
            }
            let sOrigin = coreAnimationOrigin(
                cardSize: stickerImg.size,
                canvasSize: renderSize,
                position: stickerPosition,
                margin: margin
            )
            let stickerLayer = CALayer()
            stickerLayer.frame = CGRect(origin: sOrigin, size: stickerImg.size)
            stickerLayer.contents = stickerCG
            stickerLayer.contentsGravity = .resizeAspect
            parentLayer.addSublayer(stickerLayer)
        }

        videoComposition.animationTool = AVVideoCompositionCoreAnimationTool(
            postProcessingAsVideoLayer: videoLayer,
            in: parentLayer
        )

        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("NgocTime_\(UUID().uuidString).mp4")
        try? FileManager.default.removeItem(at: outputURL)

        guard let exportSession = AVAssetExportSession(
            asset: composition,
            presetName: AVAssetExportPresetHighestQuality
        ) else {
            throw CompositorError.exportSessionFailed("Không khởi tạo được bộ xuất video.")
        }

        exportSession.outputURL = outputURL
        exportSession.outputFileType = .mp4
        exportSession.videoComposition = videoComposition
        exportSession.shouldOptimizeForNetworkUse = true

        await exportSession.export()

        if exportSession.status == .completed {
            return outputURL
        }
        throw CompositorError.exportSessionFailed(
            exportSession.error?.localizedDescription ?? "Xuất video đóng dấu thất bại."
        )
    }

    private static func coreAnimationOrigin(
        cardSize: CGSize,
        canvasSize: CGSize,
        position: WatermarkPosition,
        margin: CGFloat
    ) -> CGPoint {
        // Trong CoreAnimation mặc định (isGeometryFlipped = false), y = 0 là cạnh dưới.
        switch position {
        case .bottomLeft:
            return CGPoint(x: margin, y: margin)
        case .bottomRight:
            return CGPoint(x: max(margin, canvasSize.width - cardSize.width - margin), y: margin)
        case .topLeft:
            return CGPoint(x: margin, y: max(margin, canvasSize.height - cardSize.height - margin))
        case .topRight:
            return CGPoint(
                x: max(margin, canvasSize.width - cardSize.width - margin),
                y: max(margin, canvasSize.height - cardSize.height - margin)
            )
        }
    }
}
