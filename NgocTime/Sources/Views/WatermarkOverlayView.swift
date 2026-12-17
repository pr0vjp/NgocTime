import SwiftUI

/// Hiển thị dấu NgọcTime WYSIWYG ngay trên khung ngắm camera hoặc ảnh xem trước.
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
