import SwiftUI

/// Hiển thị dấu NgọcTime WYSIWYG (kèm tem kiểm định nổi ở góc đối diện nếu bật) ngay trên khung ngắm camera/ảnh.
struct WatermarkOverlayView: View {
    let data: StampData
    let config: WatermarkConfig
    let containerWidth: CGFloat
    var onTap: (() -> Void)? = nil

    var body: some View {
        let cardWidth = min(max(190, containerWidth * 0.66 * CGFloat(config.scale)), containerWidth * 0.92)
        let cardImage = WatermarkRenderer.renderWatermarkCard(
            data: data,
            config: config,
            targetCardWidth: cardWidth
        )
        let stickerSize = max(72, containerWidth * 0.19 * CGFloat(config.scale))
        let stickerImage = WatermarkRenderer.renderStickerStamp(
            sticker: config.sticker,
            customText: config.customStickerText,
            date: data.date,
            targetSize: stickerSize
        )

        ZStack {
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
                        .frame(width: cardWidth)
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
    }
}
