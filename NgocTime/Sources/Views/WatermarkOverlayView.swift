import SwiftUI

/// Hiển thị dấu NgọcTime WYSIWYG (kèm tem kiểm định nổi), tự động xoay theo hướng cầm máy dọc/ngang.
struct WatermarkOverlayView: View {
    let data: StampData
    let config: WatermarkConfig
    let containerSize: CGSize
    var orientation: DeviceCaptureOrientation = .portrait
    var onTap: (() -> Void)? = nil

    var body: some View {
        let virtualW = orientation.isLandscape ? containerSize.height : containerSize.width
        let virtualH = orientation.isLandscape ? containerSize.width : containerSize.height
        let minSide = max(120, min(virtualW, virtualH))

        let cardWidth = min(max(180, minSide * 0.66 * CGFloat(config.scale)), max(180, virtualW * 0.90))
        let cardImage = WatermarkRenderer.renderWatermarkCard(
            data: data,
            config: config,
            targetCardWidth: cardWidth
        )
        let stickerSize = max(64, minSide * 0.18 * CGFloat(config.scale))
        let stickerImage = WatermarkRenderer.renderStickerStamp(
            sticker: config.sticker,
            customText: config.customStickerText,
            date: data.date,
            targetSize: stickerSize
        )

        ZStack {
            // Logo riêng ở góc trên (nếu chọn logoPlacement == .topCorner)
            if config.logoMode != .off, config.logoPlacement == .topCorner, let logoImg = data.customLogo {
                let logoDim = max(36, minSide * 0.12 * CGFloat(config.logoScale))
                VStack {
                    HStack {
                        if config.position == .topLeft {
                            Spacer(minLength: 0)
                        }
                        Image(uiImage: logoImg)
                            .resizable()
                            .aspectRatio(contentMode: config.logoShape == .original ? .fit : .fill)
                            .frame(width: logoDim, height: logoDim)
                            .clipShape(RoundedRectangle(cornerRadius: config.logoShape == .circle ? logoDim / 2 : (config.logoShape == .rounded ? logoDim * 0.22 : 0)))
                            .allowsHitTesting(false)
                        if config.position != .topLeft {
                            Spacer(minLength: 0)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(12)
            }

            // Tem / con dấu kiểm định ở góc đối diện
            if let sImg = stickerImage {
                VStack {
                    if config.position == .topLeft || config.position == .topRight {
                        Spacer(minLength: 0)
                    }
                    HStack {
                        if config.position == .bottomLeft || config.position == .topLeft {
                            Spacer(minLength: 0)
                        }
                        Image(uiImage: sImg)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: stickerSize * 1.45)
                            .allowsHitTesting(false)
                        if config.position == .bottomRight || config.position == .topRight {
                            Spacer(minLength: 0)
                        }
                    }
                    if config.position == .bottomLeft || config.position == .bottomRight {
                        Spacer(minLength: 0)
                    }
                }
                .padding(12)
            }

            // Thẻ watermark chính
            VStack {
                if config.position == .bottomLeft || config.position == .bottomRight {
                    Spacer(minLength: 0)
                }
                HStack {
                    if config.position == .bottomRight || config.position == .topRight {
                        Spacer(minLength: 0)
                    }

                    Image(uiImage: cardImage)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: cardImage.size.width, height: cardImage.size.height)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            onTap?()
                        }

                    if config.position == .bottomLeft || config.position == .topLeft {
                        Spacer(minLength: 0)
                    }
                }
                if config.position == .topLeft || config.position == .topRight {
                    Spacer(minLength: 0)
                }
            }
            .padding(12)
        }
        .frame(width: max(1, virtualW), height: max(1, virtualH))
        .rotationEffect(.degrees(orientation.uiRotationDegrees))
        .frame(width: max(1, containerSize.width), height: max(1, containerSize.height))
        .animation(.easeInOut(duration: 0.25), value: orientation)
    }
}
