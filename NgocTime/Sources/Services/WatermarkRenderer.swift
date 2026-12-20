import UIKit

/// Bộ vẽ dấu thời gian & vị trí bằng CoreGraphics thuần để đảm bảo WYSIWYG tuyệt đối giữa Live Preview, Ảnh chụp, Ảnh Import và Video Export.
enum WatermarkRenderer {

    private static let designWidth: CGFloat = 360.0

    // MARK: - Public API

    /// Render thẻ dấu NgọcTime với chiều rộng mục tiêu (điểm ảnh logic) và trả về UIImage trong suốt vừa khít.
    static func renderWatermarkCard(
        data: StampData,
        config: WatermarkConfig,
        targetCardWidth: CGFloat,
        renderScale: CGFloat = UIScreen.main.scale
    ) -> UIImage {
        let clampedWidth = max(180, targetCardWidth)
        let s = clampedWidth / designWidth

        switch config.template {
        case .timemarkClassic:
            return renderTimemarkClassic(data: data, config: config, width: clampedWidth, s: s, renderScale: renderScale)
        case .fieldReport:
            return renderFieldReport(data: data, config: config, width: clampedWidth, s: s, renderScale: renderScale)
        case .deliveryCheck:
            return renderDeliveryCheck(data: data, config: config, width: clampedWidth, s: s, renderScale: renderScale)
        case .mapCard:
            return renderMapCard(data: data, config: config, width: clampedWidth, s: s, renderScale: renderScale)
        case .minimal:
            return renderMinimal(data: data, config: config, width: clampedWidth, s: s, renderScale: renderScale)
        }
    }

    /// Đóng dấu trực tiếp lên ảnh theo kích thước thực của ảnh.
    static func stampPhoto(_ sourceImage: UIImage, data: StampData, config: WatermarkConfig) -> UIImage {
        let base = normalizedUpImage(sourceImage)
        let imgSize = base.size
        let minSide = min(imgSize.width, imgSize.height)

        // Tính chiều rộng thẻ theo tỷ lệ cạnh ngắn ảnh và độ phóng to người dùng chọn
        let rawCardWidth = minSide * 0.64 * CGFloat(config.scale)
        let cardWidth = min(max(220, rawCardWidth), imgSize.width * 0.90)
        let card = renderWatermarkCard(data: data, config: config, targetCardWidth: cardWidth, renderScale: 1.0)

        let margin = max(16, minSide * 0.032)
        let origin = cardOrigin(
            cardSize: card.size,
            canvasSize: imgSize,
            position: config.position,
            margin: margin
        )

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: imgSize, format: format)
        return renderer.image { _ in
            base.draw(in: CGRect(origin: .zero, size: imgSize))
            card.draw(in: CGRect(origin: origin, size: card.size))
        }
    }

    /// Chuẩn hóa hướng ảnh về .up, lật gương nếu cần và cắt theo tỷ lệ khung ngắm.
    static func normalizeAndCrop(
        _ image: UIImage,
        aspectRatio: AspectRatioOption,
        mirrorHorizontally: Bool
    ) -> UIImage {
        var up = normalizedUpImage(image)
        if mirrorHorizontally {
            let fmt = UIGraphicsImageRendererFormat()
            fmt.scale = 1.0
            let renderer = UIGraphicsImageRenderer(size: up.size, format: fmt)
            up = renderer.image { ctx in
                ctx.cgContext.translateBy(x: up.size.width, y: 0)
                ctx.cgContext.scaleBy(x: -1, y: 1)
                up.draw(in: CGRect(origin: .zero, size: up.size))
            }
        }

        let targetRatio = aspectRatio.portraitWidthOverHeight
        let currentRatio = up.size.width / max(1, up.size.height)
        if abs(currentRatio - targetRatio) < 0.015 {
            return up
        }

        let cropRect: CGRect
        if currentRatio > targetRatio {
            // Ảnh rộng hơn tỷ lệ đích -> cắt 2 bên
            let newW = up.size.height * targetRatio
            cropRect = CGRect(x: (up.size.width - newW) / 2.0, y: 0, width: newW, height: up.size.height)
        } else {
            // Ảnh cao hơn tỷ lệ đích -> cắt trên dưới
            let newH = up.size.width / targetRatio
            cropRect = CGRect(x: 0, y: (up.size.height - newH) / 2.0, width: up.size.width, height: newH)
        }

        guard let cg = up.cgImage?.cropping(to: cropRect.integral) else {
            return up
        }
        return UIImage(cgImage: cg, scale: 1.0, orientation: .up)
    }

    static func normalizedUpImage(_ image: UIImage) -> UIImage {
        if image.imageOrientation == .up && image.scale == 1.0 {
            return image
        }
        let pixelSize = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        let renderer = UIGraphicsImageRenderer(size: pixelSize, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: pixelSize))
        }
    }

    static func cardOrigin(
        cardSize: CGSize,
        canvasSize: CGSize,
        position: WatermarkPosition,
        margin: CGFloat
    ) -> CGPoint {
        switch position {
        case .bottomLeft:
            return CGPoint(x: margin, y: max(margin, canvasSize.height - cardSize.height - margin))
        case .bottomRight:
            return CGPoint(x: max(margin, canvasSize.width - cardSize.width - margin), y: max(margin, canvasSize.height - cardSize.height - margin))
        case .topLeft:
            return CGPoint(x: margin, y: margin)
        case .topRight:
            return CGPoint(x: max(margin, canvasSize.width - cardSize.width - margin), y: margin)
        }
    }

    // MARK: - Template 1: Timemark Cổ điển

    private static func renderTimemarkClassic(
        data: StampData,
        config: WatermarkConfig,
        width: CGFloat,
        s: CGFloat,
        renderScale: CGFloat
    ) -> UIImage {
        let accent = UIColor(hex: config.accentHex)
        let pad = 12 * s
        let barW = 4.5 * s
        let mapSide: CGFloat = (config.showMiniMap && data.hasValidLocation) ? 74 * s : 0
        let mapGap: CGFloat = mapSide > 0 ? 10 * s : 0

        let textLeft = pad + barW + 10 * s
        let textRight = width - pad - (mapSide > 0 ? (mapSide + mapGap) : 0)
        let textWidth = max(100, textRight - textLeft)

        let lines = buildMetadataLines(data: data, config: config, includeDateOnSecondRow: false)
        let timeStr = config.showTime ? DateFormatters.formattedTime(data.date, showSeconds: config.showSeconds, use24Hour: config.use24Hour) : ""
        let dateStr = config.showDate ? DateFormatters.formattedDate(data.date, includeWeekday: config.showWeekday) : ""

        let timeFont = UIFont.monospacedDigitSystemFont(ofSize: 32 * s, weight: .heavy)
        let dateFont = UIFont.systemFont(ofSize: 13.5 * s, weight: .semibold)
        let metaFont = UIFont.systemFont(ofSize: 11.8 * s, weight: .medium)
        let badgeFont = UIFont.systemFont(ofSize: 10.5 * s, weight: .bold)

        var y: CGFloat = pad
        var timeRect = CGRect.zero
        if !timeStr.isEmpty {
            let h = measureText(timeStr, font: timeFont, width: textWidth, maxLines: 1).height
            timeRect = CGRect(x: textLeft, y: y, width: textWidth, height: h)
            y += h + 2 * s
        }

        var dateRect = CGRect.zero
        if !dateStr.isEmpty {
            let h = measureText(dateStr, font: dateFont, width: textWidth, maxLines: 1).height
            dateRect = CGRect(x: textLeft, y: y, width: textWidth, height: h)
            y += h + 6 * s
        }

        var metaRects: [(String, CGRect, UIColor)] = []
        for item in lines {
            let h = measureText(item.text, font: metaFont, width: textWidth, maxLines: 3).height
            metaRects.append((item.text, CGRect(x: textLeft, y: y, width: textWidth, height: h), item.color))
            y += h + 3 * s
        }

        var badgeRect = CGRect.zero
        if config.showVerifiedBadge {
            let badgeText = config.customBadgeText.isEmpty ? "NgọcTime • Đã xác thực" : config.customBadgeText
            let h = measureText(badgeText, font: badgeFont, width: textWidth, maxLines: 1).height + 6 * s
            y += 3 * s
            badgeRect = CGRect(x: textLeft, y: y, width: min(textWidth, measureText(badgeText, font: badgeFont, width: textWidth, maxLines: 1).width + 16 * s), height: h)
            y += h
        }

        let logoSize: CGFloat = (data.customLogo != nil) ? 28 * s : 0
        let rightContentHeight = mapSide + (logoSize > 0 ? logoSize + 8 * s : 0)
        let totalHeight = max(y + pad, rightContentHeight + pad * 2)

        return drawCard(size: CGSize(width: width, height: totalHeight), renderScale: renderScale) { cg in
            let cardRect = CGRect(x: 0, y: 0, width: width, height: totalHeight)
            if config.backgroundOpacity > 0.02 {
                let bgPath = UIBezierPath(roundedRect: cardRect, cornerRadius: 12 * s)
                UIColor.black.withAlphaComponent(CGFloat(config.backgroundOpacity)).setFill()
                bgPath.fill()
                UIColor.white.withAlphaComponent(0.14).setStroke()
                bgPath.lineWidth = max(1, 1 * s)
                bgPath.stroke()
            }

            // Thanh nhấn bên trái
            let barRect = CGRect(x: pad, y: pad, width: barW, height: totalHeight - pad * 2)
            accent.setFill()
            UIBezierPath(roundedRect: barRect, cornerRadius: barW / 2).fill()

            if !timeStr.isEmpty {
                drawShadowText(timeStr, in: timeRect, font: timeFont, color: .white, s: s, maxLines: 1)
            }
            if !dateStr.isEmpty {
                drawShadowText(dateStr, in: dateRect, font: dateFont, color: accent, s: s, maxLines: 1)
            }
            for (text, rect, color) in metaRects {
                drawShadowText(text, in: rect, font: metaFont, color: color, s: s, maxLines: 3)
            }
            if config.showVerifiedBadge {
                let badgeText = config.customBadgeText.isEmpty ? "NgọcTime • Đã xác thực" : config.customBadgeText
                let pill = UIBezierPath(roundedRect: badgeRect, cornerRadius: badgeRect.height / 2)
                accent.withAlphaComponent(0.22).setFill()
                pill.fill()
                accent.withAlphaComponent(0.65).setStroke()
                pill.lineWidth = max(0.8, 1 * s)
                pill.stroke()
                let innerRect = badgeRect.insetBy(dx: 8 * s, dy: 3 * s)
                drawShadowText(badgeText, in: innerRect, font: badgeFont, color: accent, s: s, maxLines: 1)
            }

            // Bản đồ mini & Logo bên phải
            var rightY = pad
            if let logo = data.customLogo {
                let logoRect = CGRect(x: width - pad - logoSize, y: rightY, width: logoSize, height: logoSize)
                drawRoundedImage(logo, in: logoRect, radius: 6 * s, cg: cg)
                rightY += logoSize + 8 * s
            }
            if mapSide > 0 {
                let mapRect = CGRect(x: width - pad - mapSide, y: max(rightY, totalHeight - pad - mapSide), width: mapSide, height: mapSide)
                drawMiniMapBox(data.mapSnapshot, in: mapRect, radius: 8 * s, accent: accent, s: s, cg: cg)
            }
        }
    }

    // MARK: - Template 2: Báo cáo Công trường

    private static func renderFieldReport(
        data: StampData,
        config: WatermarkConfig,
        width: CGFloat,
        s: CGFloat,
        renderScale: CGFloat
    ) -> UIImage {
        let accent = UIColor(hex: config.accentHex)
        let pad = 11 * s
        let headerH = 28 * s
        let mapSide: CGFloat = (config.showMiniMap && data.hasValidLocation) ? 72 * s : 0
        let mapGap: CGFloat = mapSide > 0 ? 10 * s : 0

        let textWidth = max(100, width - pad * 2 - (mapSide > 0 ? (mapSide + mapGap) : 0))
        let headerFont = UIFont.systemFont(ofSize: 12 * s, weight: .bold)
        let timeFont = UIFont.monospacedDigitSystemFont(ofSize: 22 * s, weight: .bold)
        let metaFont = UIFont.systemFont(ofSize: 11.5 * s, weight: .medium)

        var y = headerH + 9 * s
        let timeLine = [
            config.showTime ? DateFormatters.formattedTime(data.date, showSeconds: config.showSeconds, use24Hour: config.use24Hour) : nil,
            config.showDate ? DateFormatters.formattedDate(data.date, includeWeekday: config.showWeekday) : nil
        ].compactMap { $0 }.joined(separator: "  •  ")

        var timeRect = CGRect.zero
        if !timeLine.isEmpty {
            let h = measureText(timeLine, font: timeFont, width: textWidth, maxLines: 2).height
            timeRect = CGRect(x: pad, y: y, width: textWidth, height: h)
            y += h + 5 * s
        }

        let lines = buildMetadataLines(data: data, config: config, includeDateOnSecondRow: false)
        var metaRects: [(String, CGRect, UIColor)] = []
        for item in lines {
            let h = measureText(item.text, font: metaFont, width: textWidth, maxLines: 3).height
            metaRects.append((item.text, CGRect(x: pad, y: y, width: textWidth, height: h), item.color))
            y += h + 3 * s
        }

        let totalHeight = max(y + pad, headerH + mapSide + pad * 2)

        return drawCard(size: CGSize(width: width, height: totalHeight), renderScale: renderScale) { cg in
            let cardRect = CGRect(x: 0, y: 0, width: width, height: totalHeight)
            let bgAlpha = max(0.35, config.backgroundOpacity)
            let bgPath = UIBezierPath(roundedRect: cardRect, cornerRadius: 10 * s)
            UIColor.black.withAlphaComponent(CGFloat(bgAlpha)).setFill()
            bgPath.fill()

            // Thanh tiêu đề trên cùng
            cg.saveGState()
            bgPath.addClip()
            let headerRect = CGRect(x: 0, y: 0, width: width, height: headerH)
            accent.setFill()
            cg.fill(headerRect)
            cg.restoreGState()

            let titleText = !config.projectName.isEmpty
                ? config.projectName.uppercased()
                : (config.showVerifiedBadge ? (config.customBadgeText.isEmpty ? "NGỌCTIME • BÁO CÁO HIỆN TRƯỜNG" : config.customBadgeText.uppercased()) : "BÁO CÁO HIỆN TRƯỜNG")

            let logoW: CGFloat = (data.customLogo != nil) ? 20 * s : 0
            if let logo = data.customLogo {
                drawRoundedImage(logo, in: CGRect(x: pad, y: (headerH - logoW) / 2, width: logoW, height: logoW), radius: 4 * s, cg: cg)
            }
            let titleX = pad + (logoW > 0 ? logoW + 6 * s : 0)
            let titleWidth = max(40, width - titleX - 80 * s)
            let titleRect = CGRect(x: titleX, y: (headerH - 15 * s) / 2, width: titleWidth, height: 16 * s)
            drawPlainText(titleText, in: titleRect, font: headerFont, color: .black, maxLines: 1)

            let codeRect = CGRect(x: width - pad - 76 * s, y: (headerH - 14 * s) / 2, width: 76 * s, height: 15 * s)
            drawPlainText(data.verificationCode, in: codeRect, font: UIFont.monospacedSystemFont(ofSize: 10.5 * s, weight: .bold), color: UIColor.black.withAlphaComponent(0.75), alignment: .right, maxLines: 1)

            if !timeLine.isEmpty {
                drawShadowText(timeLine, in: timeRect, font: timeFont, color: .white, s: s, maxLines: 2)
            }
            for (text, rect, color) in metaRects {
                drawShadowText(text, in: rect, font: metaFont, color: color, s: s, maxLines: 3)
            }
            if mapSide > 0 {
                let mapRect = CGRect(x: width - pad - mapSide, y: headerH + 9 * s, width: mapSide, height: mapSide)
                drawMiniMapBox(data.mapSnapshot, in: mapRect, radius: 6 * s, accent: accent, s: s, cg: cg)
            }
        }
    }

    // MARK: - Template 3: Giao hàng / Check-in

    private static func renderDeliveryCheck(
        data: StampData,
        config: WatermarkConfig,
        width: CGFloat,
        s: CGFloat,
        renderScale: CGFloat
    ) -> UIImage {
        let accent = UIColor(hex: config.accentHex)
        let pad = 12 * s
        let mapSide: CGFloat = (config.showMiniMap && data.hasValidLocation) ? 68 * s : 0
        let mapGap: CGFloat = mapSide > 0 ? 10 * s : 0
        let textWidth = max(100, width - pad * 2 - (mapSide > 0 ? (mapSide + mapGap) : 0))

        let pillFont = UIFont.systemFont(ofSize: 11 * s, weight: .heavy)
        let timeFont = UIFont.monospacedDigitSystemFont(ofSize: 28 * s, weight: .heavy)
        let dateFont = UIFont.systemFont(ofSize: 13 * s, weight: .semibold)
        let metaFont = UIFont.systemFont(ofSize: 11.5 * s, weight: .medium)

        var y = pad
        let badgeTitle = config.customBadgeText.isEmpty ? "CHECK-IN THÀNH CÔNG" : config.customBadgeText.uppercased()
        let pillW = min(textWidth, measureText(badgeTitle, font: pillFont, width: textWidth, maxLines: 1).width + 18 * s)
        let pillRect = CGRect(x: pad, y: y, width: pillW, height: 22 * s)
        y += 22 * s + 6 * s

        let timeStr = config.showTime ? DateFormatters.formattedTime(data.date, showSeconds: config.showSeconds, use24Hour: config.use24Hour) : ""
        var timeRect = CGRect.zero
        if !timeStr.isEmpty {
            let h = measureText(timeStr, font: timeFont, width: textWidth, maxLines: 1).height
            timeRect = CGRect(x: pad, y: y, width: textWidth, height: h)
            y += h + 2 * s
        }

        let dateStr = config.showDate ? DateFormatters.formattedDate(data.date, includeWeekday: config.showWeekday) : ""
        var dateRect = CGRect.zero
        if !dateStr.isEmpty {
            let h = measureText(dateStr, font: dateFont, width: textWidth, maxLines: 1).height
            dateRect = CGRect(x: pad, y: y, width: textWidth, height: h)
            y += h + 5 * s
        }

        let lines = buildMetadataLines(data: data, config: config, includeDateOnSecondRow: false)
        var metaRects: [(String, CGRect, UIColor)] = []
        for item in lines {
            let h = measureText(item.text, font: metaFont, width: textWidth, maxLines: 3).height
            metaRects.append((item.text, CGRect(x: pad, y: y, width: textWidth, height: h), item.color))
            y += h + 3 * s
        }

        let codeText = "Mã xác thực: \(data.verificationCode)"
        let codeH = measureText(codeText, font: UIFont.monospacedSystemFont(ofSize: 10.5 * s, weight: .semibold), width: textWidth, maxLines: 1).height
        let codeRect = CGRect(x: pad, y: y + 2 * s, width: textWidth, height: codeH)
        y += codeH + 2 * s

        let totalHeight = max(y + pad, mapSide + pad * 2)

        return drawCard(size: CGSize(width: width, height: totalHeight), renderScale: renderScale) { cg in
            let cardRect = CGRect(x: 0, y: 0, width: width, height: totalHeight)
            let bgAlpha = max(0.28, config.backgroundOpacity)
            let bgPath = UIBezierPath(roundedRect: cardRect, cornerRadius: 14 * s)
            UIColor(red: 0.05, green: 0.08, blue: 0.14, alpha: CGFloat(bgAlpha)).setFill()
            bgPath.fill()
            accent.withAlphaComponent(0.5).setStroke()
            bgPath.lineWidth = max(1, 1.2 * s)
            bgPath.stroke()

            if config.showVerifiedBadge {
                accent.setFill()
                UIBezierPath(roundedRect: pillRect, cornerRadius: 11 * s).fill()
                drawPlainText(badgeTitle, in: pillRect.insetBy(dx: 9 * s, dy: 4 * s), font: pillFont, color: .black, maxLines: 1)
            }
            if !timeStr.isEmpty {
                drawShadowText(timeStr, in: timeRect, font: timeFont, color: .white, s: s, maxLines: 1)
            }
            if !dateStr.isEmpty {
                drawShadowText(dateStr, in: dateRect, font: dateFont, color: accent, s: s, maxLines: 1)
            }
            for (text, rect, color) in metaRects {
                drawShadowText(text, in: rect, font: metaFont, color: color, s: s, maxLines: 3)
            }
            drawShadowText(codeText, in: codeRect, font: UIFont.monospacedSystemFont(ofSize: 10.5 * s, weight: .semibold), color: UIColor.white.withAlphaComponent(0.72), s: s, maxLines: 1)

            if mapSide > 0 {
                let mapRect = CGRect(x: width - pad - mapSide, y: pad, width: mapSide, height: mapSide)
                drawMiniMapBox(data.mapSnapshot, in: mapRect, radius: 10 * s, accent: accent, s: s, cg: cg)
            }
        }
    }

    // MARK: - Template 4: Thẻ Bản đồ lớn

    private static func renderMapCard(
        data: StampData,
        config: WatermarkConfig,
        width: CGFloat,
        s: CGFloat,
        renderScale: CGFloat
    ) -> UIImage {
        let accent = UIColor(hex: config.accentHex)
        let pad = 10 * s
        let mapSide: CGFloat = (config.showMiniMap && data.hasValidLocation) ? 94 * s : 0
        let mapGap: CGFloat = mapSide > 0 ? 10 * s : 0
        let textLeft = pad + (mapSide > 0 ? mapSide + mapGap : 0)
        let textWidth = max(100, width - textLeft - pad)

        let timeFont = UIFont.monospacedDigitSystemFont(ofSize: 25 * s, weight: .bold)
        let dateFont = UIFont.systemFont(ofSize: 12.5 * s, weight: .semibold)
        let metaFont = UIFont.systemFont(ofSize: 11.2 * s, weight: .medium)

        var y = pad
        let timeStr = config.showTime ? DateFormatters.formattedTime(data.date, showSeconds: config.showSeconds, use24Hour: config.use24Hour) : ""
        var timeRect = CGRect.zero
        if !timeStr.isEmpty {
            let h = measureText(timeStr, font: timeFont, width: textWidth, maxLines: 1).height
            timeRect = CGRect(x: textLeft, y: y, width: textWidth, height: h)
            y += h + 2 * s
        }

        let dateStr = config.showDate ? DateFormatters.formattedDate(data.date, includeWeekday: config.showWeekday) : ""
        var dateRect = CGRect.zero
        if !dateStr.isEmpty {
            let h = measureText(dateStr, font: dateFont, width: textWidth, maxLines: 1).height
            dateRect = CGRect(x: textLeft, y: y, width: textWidth, height: h)
            y += h + 5 * s
        }

        let lines = buildMetadataLines(data: data, config: config, includeDateOnSecondRow: false)
        var metaRects: [(String, CGRect, UIColor)] = []
        for item in lines {
            let h = measureText(item.text, font: metaFont, width: textWidth, maxLines: 3).height
            metaRects.append((item.text, CGRect(x: textLeft, y: y, width: textWidth, height: h), item.color))
            y += h + 3 * s
        }

        let totalHeight = max(y + pad, mapSide + pad * 2)

        return drawCard(size: CGSize(width: width, height: totalHeight), renderScale: renderScale) { cg in
            let cardRect = CGRect(x: 0, y: 0, width: width, height: totalHeight)
            let bgAlpha = max(0.30, config.backgroundOpacity)
            let bgPath = UIBezierPath(roundedRect: cardRect, cornerRadius: 12 * s)
            UIColor.black.withAlphaComponent(CGFloat(bgAlpha)).setFill()
            bgPath.fill()
            UIColor.white.withAlphaComponent(0.18).setStroke()
            bgPath.lineWidth = max(1, 1 * s)
            bgPath.stroke()

            if mapSide > 0 {
                let mapRect = CGRect(x: pad, y: (totalHeight - mapSide) / 2, width: mapSide, height: mapSide)
                drawMiniMapBox(data.mapSnapshot, in: mapRect, radius: 9 * s, accent: accent, s: s, cg: cg)
            }
            if !timeStr.isEmpty {
                drawShadowText(timeStr, in: timeRect, font: timeFont, color: .white, s: s, maxLines: 1)
            }
            if !dateStr.isEmpty {
                drawShadowText(dateStr, in: dateRect, font: dateFont, color: accent, s: s, maxLines: 1)
            }
            for (text, rect, color) in metaRects {
                drawShadowText(text, in: rect, font: metaFont, color: color, s: s, maxLines: 3)
            }
        }
    }

    // MARK: - Template 5: Tối giản không khung

    private static func renderMinimal(
        data: StampData,
        config: WatermarkConfig,
        width: CGFloat,
        s: CGFloat,
        renderScale: CGFloat
    ) -> UIImage {
        let accent = UIColor(hex: config.accentHex)
        let pad = 6 * s
        let textWidth = width - pad * 2

        let timeFont = UIFont.monospacedDigitSystemFont(ofSize: 30 * s, weight: .bold)
        let dateFont = UIFont.systemFont(ofSize: 13.5 * s, weight: .semibold)
        let metaFont = UIFont.systemFont(ofSize: 12 * s, weight: .medium)

        var y = pad
        let timeStr = config.showTime ? DateFormatters.formattedTime(data.date, showSeconds: config.showSeconds, use24Hour: config.use24Hour) : ""
        var timeRect = CGRect.zero
        if !timeStr.isEmpty {
            let h = measureText(timeStr, font: timeFont, width: textWidth, maxLines: 1).height
            timeRect = CGRect(x: pad, y: y, width: textWidth, height: h)
            y += h + 2 * s
        }

        let dateStr = config.showDate ? DateFormatters.formattedDate(data.date, includeWeekday: config.showWeekday) : ""
        var dateRect = CGRect.zero
        if !dateStr.isEmpty {
            let h = measureText(dateStr, font: dateFont, width: textWidth, maxLines: 1).height
            dateRect = CGRect(x: pad, y: y, width: textWidth, height: h)
            y += h + 4 * s
        }

        let lines = buildMetadataLines(data: data, config: config, includeDateOnSecondRow: false)
        var metaRects: [(String, CGRect, UIColor)] = []
        for item in lines {
            let h = measureText(item.text, font: metaFont, width: textWidth, maxLines: 3).height
            metaRects.append((item.text, CGRect(x: pad, y: y, width: textWidth, height: h), item.color))
            y += h + 2.5 * s
        }

        let totalHeight = y + pad
        return drawCard(size: CGSize(width: width, height: totalHeight), renderScale: renderScale) { _ in
            if !timeStr.isEmpty {
                drawShadowText(timeStr, in: timeRect, font: timeFont, color: .white, s: s, maxLines: 1)
            }
            if !dateStr.isEmpty {
                drawShadowText(dateStr, in: dateRect, font: dateFont, color: accent, s: s, maxLines: 1)
            }
            for (text, rect, color) in metaRects {
                drawShadowText(text, in: rect, font: metaFont, color: color, s: s, maxLines: 3)
            }
        }
    }

    // MARK: - Helpers

    private struct MetaLine {
        let text: String
        let color: UIColor
    }

    private static func buildMetadataLines(
        data: StampData,
        config: WatermarkConfig,
        includeDateOnSecondRow: Bool
    ) -> [MetaLine] {
        var result: [MetaLine] = []
        if includeDateOnSecondRow && config.showDate {
            result.append(MetaLine(text: DateFormatters.formattedDate(data.date, includeWeekday: config.showWeekday), color: .white))
        }
        if config.showAddress && !data.address.isEmpty {
            result.append(MetaLine(text: "📍 \(data.address)", color: UIColor.white.withAlphaComponent(0.96)))
        }
        if config.showCoordinates {
            result.append(MetaLine(text: "🌐 \(data.coordinatesText)", color: UIColor.white.withAlphaComponent(0.84)))
        }
        if config.showAltitude && data.hasValidLocation {
            result.append(MetaLine(text: "⛰ \(data.altitudeText)", color: UIColor.white.withAlphaComponent(0.84)))
        }
        if config.showProjectName && !config.projectName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            result.append(MetaLine(text: "📁 \(config.projectName)", color: UIColor.white.withAlphaComponent(0.95)))
        }
        if config.showPersonName && !config.personName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            result.append(MetaLine(text: "👤 \(config.personName)", color: UIColor.white.withAlphaComponent(0.95)))
        }
        if config.showNote && !config.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            result.append(MetaLine(text: "📝 \(config.note)", color: UIColor.white.withAlphaComponent(0.92)))
        }
        return result
    }

    private static func drawCard(
        size: CGSize,
        renderScale: CGFloat,
        drawing: (CGContext) -> Void
    ) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = renderScale
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { ctx in
            drawing(ctx.cgContext)
        }
    }

    private static func drawMiniMapBox(
        _ snapshot: UIImage?,
        in rect: CGRect,
        radius: CGFloat,
        accent: UIColor,
        s: CGFloat,
        cg: CGContext
    ) {
        let path = UIBezierPath(roundedRect: rect, cornerRadius: radius)
        cg.saveGState()
        path.addClip()
        if let snapshot = snapshot {
            snapshot.draw(in: rect)
        } else {
            UIColor(red: 0.12, green: 0.18, blue: 0.28, alpha: 0.9).setFill()
            cg.fill(rect)
            let label = "Bản đồ"
            let font = UIFont.systemFont(ofSize: 10 * s, weight: .semibold)
            drawPlainText(label, in: rect.insetBy(dx: 4 * s, dy: rect.height / 2 - 7 * s), font: font, color: UIColor.white.withAlphaComponent(0.7), alignment: .center, maxLines: 1)
        }
        cg.restoreGState()
        accent.withAlphaComponent(0.8).setStroke()
        path.lineWidth = max(1, 1.4 * s)
        path.stroke()
    }

    private static func drawRoundedImage(
        _ image: UIImage,
        in rect: CGRect,
        radius: CGFloat,
        cg: CGContext
    ) {
        let path = UIBezierPath(roundedRect: rect, cornerRadius: radius)
        cg.saveGState()
        path.addClip()
        image.draw(in: rect)
        cg.restoreGState()
    }

    private static func measureText(
        _ text: String,
        font: UIFont,
        width: CGFloat,
        maxLines: Int
    ) -> CGSize {
        let para = NSMutableParagraphStyle()
        para.lineBreakMode = .byTruncatingTail
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .paragraphStyle: para
        ]
        let maxHeight = font.lineHeight * CGFloat(maxLines) + 4
        let rect = (text as NSString).boundingRect(
            with: CGSize(width: width, height: maxHeight),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: attrs,
            context: nil
        )
        return CGSize(width: ceil(rect.width), height: ceil(rect.height))
    }

    private static func drawShadowText(
        _ text: String,
        in rect: CGRect,
        font: UIFont,
        color: UIColor,
        s: CGFloat,
        alignment: NSTextAlignment = .left,
        maxLines: Int
    ) {
        let shadow = NSShadow()
        shadow.shadowColor = UIColor.black.withAlphaComponent(0.82)
        shadow.shadowOffset = CGSize(width: 0, height: 1 * s)
        shadow.shadowBlurRadius = 2.4 * s

        let para = NSMutableParagraphStyle()
        para.alignment = alignment
        para.lineBreakMode = .byTruncatingTail

        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .shadow: shadow,
            .paragraphStyle: para
        ]
        (text as NSString).draw(with: rect, options: [.usesLineFragmentOrigin, .usesFontLeading, .truncatesLastVisibleLine], attributes: attrs, context: nil)
    }

    private static func drawPlainText(
        _ text: String,
        in rect: CGRect,
        font: UIFont,
        color: UIColor,
        alignment: NSTextAlignment = .left,
        maxLines: Int = 1
    ) {
        let para = NSMutableParagraphStyle()
        para.alignment = alignment
        para.lineBreakMode = .byTruncatingTail
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: para
        ]
        (text as NSString).draw(with: rect, options: [.usesLineFragmentOrigin, .usesFontLeading, .truncatesLastVisibleLine], attributes: attrs, context: nil)
    }
}
