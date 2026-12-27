import UIKit

/// Bộ vẽ dấu thời gian & vị trí bằng CoreGraphics thuần cho 10 mẫu Timemark, la bàn vector và tem kiểm định.
enum WatermarkRenderer {

    private static let designWidth: CGFloat = 360.0

    // MARK: - Public API

    static func renderWatermarkCard(
        data: StampData,
        config: WatermarkConfig,
        targetCardWidth: CGFloat,
        renderScale: CGFloat = UIScreen.main.scale
    ) -> UIImage {
        let clampedWidth = max(180, targetCardWidth)
        let s = clampedWidth / designWidth

        switch config.template {
        case .timemarkOriginal:
            return renderTimemarkOriginal(data: data, config: config, width: clampedWidth, s: s, renderScale: renderScale)
        case .timemarkClassic:
            return renderTimemarkClassic(data: data, config: config, width: clampedWidth, s: s, renderScale: renderScale)
        case .corporateBlue:
            return renderCorporateBlue(data: data, config: config, width: clampedWidth, s: s, renderScale: renderScale)
        case .leicaFrame:
            return renderLeicaFrame(data: data, config: config, width: clampedWidth, s: s, renderScale: renderScale)
        case .glassPill:
            return renderGlassPill(data: data, config: config, width: clampedWidth, s: s, renderScale: renderScale)
        case .attendancePro:
            return renderAttendancePro(data: data, config: config, width: clampedWidth, s: s, renderScale: renderScale)
        case .fieldReport:
            return renderFieldReport(data: data, config: config, width: clampedWidth, s: s, renderScale: renderScale)
        case .inspectionGrid:
            return renderInspectionGrid(data: data, config: config, width: clampedWidth, s: s, renderScale: renderScale)
        case .deliveryCheck:
            return renderDeliveryCheck(data: data, config: config, width: clampedWidth, s: s, renderScale: renderScale)
        case .logisticsBadge:
            return renderLogisticsBadge(data: data, config: config, width: clampedWidth, s: s, renderScale: renderScale)
        case .mapCard:
            return renderMapCard(data: data, config: config, width: clampedWidth, s: s, renderScale: renderScale)
        case .compassRadar:
            return renderCompassRadar(data: data, config: config, width: clampedWidth, s: s, renderScale: renderScale)
        case .travelPostcard:
            return renderTravelPostcard(data: data, config: config, width: clampedWidth, s: s, renderScale: renderScale)
        case .minimal:
            return renderMinimal(data: data, config: config, width: clampedWidth, s: s, renderScale: renderScale)
        }
    }

    /// Vẽ tem / con dấu kiểm định nghiêng -12° sắc nét (nền trong suốt).
    static func renderStickerStamp(
        sticker: StampSticker,
        customText: String,
        date: Date,
        targetSize: CGFloat,
        renderScale: CGFloat = UIScreen.main.scale
    ) -> UIImage? {
        guard sticker != .none else { return nil }
        let rawText = (sticker == .custom ? customText : sticker.badgeText)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let title = rawText.isEmpty ? "ĐÃ XÁC THỰC" : rawText.uppercased()
        let dateStr = DateFormatters.formattedDate(date, includeWeekday: false)
        let color = UIColor(hex: sticker.colorHex)

        let size = max(72, targetSize)
        let canvas = CGSize(width: size * 1.45, height: size * 0.92)
        let s = size / 100.0

        return drawCard(size: canvas, renderScale: renderScale) { cg in
            cg.saveGState()
            cg.translateBy(x: canvas.width / 2, y: canvas.height / 2)
            cg.rotate(by: -0.20) // ~ -11.5 độ

            let boxW = size * 1.24
            let boxH = size * 0.56
            let outerRect = CGRect(x: -boxW / 2, y: -boxH / 2, width: boxW, height: boxH)
            let innerRect = outerRect.insetBy(dx: 4 * s, dy: 4 * s)

            // Nền trắng mờ nhẹ để nổi bật trên cả nền tối lẫn nền sáng
            UIColor.black.withAlphaComponent(0.28).setFill()
            UIBezierPath(roundedRect: outerRect, cornerRadius: 7 * s).fill()

            color.withAlphaComponent(0.95).setStroke()
            let outerPath = UIBezierPath(roundedRect: outerRect, cornerRadius: 7 * s)
            outerPath.lineWidth = max(1.5, 2.8 * s)
            outerPath.stroke()

            let innerPath = UIBezierPath(roundedRect: innerRect, cornerRadius: 4.5 * s)
            innerPath.lineWidth = max(1.0, 1.2 * s)
            innerPath.stroke()

            let titleFont = UIFont.systemFont(ofSize: 13.5 * s, weight: .black)
            let dateFont = UIFont.monospacedDigitSystemFont(ofSize: 9.5 * s, weight: .bold)

            let titleRect = CGRect(x: innerRect.minX + 4 * s, y: innerRect.minY + 8 * s, width: innerRect.width - 8 * s, height: 18 * s)
            drawPlainText(title, in: titleRect, font: titleFont, color: color, alignment: .center, maxLines: 1)

            // Gạch ngang nhỏ giữa tiêu đề và ngày
            cg.setStrokeColor(color.withAlphaComponent(0.75).cgColor)
            cg.setLineWidth(max(0.8, 1.0 * s))
            cg.move(to: CGPoint(x: innerRect.minX + 12 * s, y: innerRect.midY + 3 * s))
            cg.addLine(to: CGPoint(x: innerRect.maxX - 12 * s, y: innerRect.midY + 3 * s))
            cg.strokePath()

            let dateRect = CGRect(x: innerRect.minX + 4 * s, y: innerRect.midY + 6 * s, width: innerRect.width - 8 * s, height: 14 * s)
            drawPlainText(dateStr, in: dateRect, font: dateFont, color: color.withAlphaComponent(0.95), alignment: .center, maxLines: 1)

            cg.restoreGState()
        }
    }

    /// Đóng dấu trực tiếp lên ảnh theo kích thước thực của ảnh (kèm tem kiểm định nếu bật).
    static func stampPhoto(_ sourceImage: UIImage, data: StampData, config: WatermarkConfig) -> UIImage {
        let base = normalizedUpImage(sourceImage)
        let imgSize = base.size
        let minSide = min(imgSize.width, imgSize.height)

        let rawCardWidth = minSide * 0.66 * CGFloat(config.scale)
        let cardWidth = min(max(220, rawCardWidth), imgSize.width * 0.90)
        let card = renderWatermarkCard(data: data, config: config, targetCardWidth: cardWidth, renderScale: 1.0)

        let margin = max(16, minSide * 0.032)
        let origin = cardOrigin(
            cardSize: card.size,
            canvasSize: imgSize,
            position: config.position,
            margin: margin
        )

        let stickerSize = max(90, minSide * 0.16 * CGFloat(config.scale))
        let stickerImg = renderStickerStamp(
            sticker: config.sticker,
            customText: config.customStickerText,
            date: data.date,
            targetSize: stickerSize,
            renderScale: 1.0
        )

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: imgSize, format: format)
        return renderer.image { ctx in
            base.draw(in: CGRect(origin: .zero, size: imgSize))
            card.draw(in: CGRect(origin: origin, size: card.size))

            // Vẽ Logo riêng ở góc trên nếu người dùng chọn logoPlacement == .topCorner
            if config.logoMode != .off, config.logoPlacement == .topCorner, let logo = data.customLogo {
                let logoDim = max(44, minSide * 0.11 * CGFloat(config.logoScale))
                let lx: CGFloat = (config.position == .topLeft) ? max(margin, imgSize.width - logoDim - margin) : margin
                let ly: CGFloat = margin
                drawStyledLogo(logo, in: CGRect(x: lx, y: ly, width: logoDim, height: logoDim), shape: config.logoShape, cg: ctx.cgContext)
            }

            if let sImg = stickerImg {
                let sx: CGFloat
                let sy: CGFloat
                switch config.position {
                case .bottomLeft, .topLeft:
                    sx = max(margin, imgSize.width - sImg.size.width - margin)
                    sy = (config.position == .topLeft) ? max(margin, imgSize.height - sImg.size.height - margin) : margin
                case .bottomRight, .topRight:
                    sx = margin
                    sy = (config.position == .topRight) ? max(margin, imgSize.height - sImg.size.height - margin) : margin
                }
                sImg.draw(in: CGRect(origin: CGPoint(x: sx, y: sy), size: sImg.size))
            }
        }
    }

    static func normalizeAndCrop(
        _ image: UIImage,
        aspectRatio: AspectRatioOption,
        isLandscape: Bool = false,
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

        let targetRatio = isLandscape ? aspectRatio.landscapeWidthOverHeight : aspectRatio.portraitWidthOverHeight
        let currentRatio = up.size.width / max(1, up.size.height)
        if abs(currentRatio - targetRatio) < 0.015 {
            return up
        }

        let cropRect: CGRect
        if currentRatio > targetRatio {
            let newW = up.size.height * targetRatio
            cropRect = CGRect(x: (up.size.width - newW) / 2.0, y: 0, width: newW, height: up.size.height)
        } else {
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
        let pixelSize = CGSize(width: max(1, image.size.width * image.scale), height: max(1, image.size.height * image.scale))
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

    // MARK: - 0. Timemark Chuẩn Gốc (Giống hệt Timemark thật: Giờ lớn | vạch vàng | Ngày & Thứ 2 dòng)

    private static func renderTimemarkOriginal(
        data: StampData,
        config: WatermarkConfig,
        width: CGFloat,
        s: CGFloat,
        renderScale: CGFloat
    ) -> UIImage {
        let accent = UIColor(hex: config.accentHex)
        let pad = 10 * s
        let mapSide: CGFloat = (config.showMiniMap && data.hasValidLocation) ? 64 * s : 0
        let mapGap: CGFloat = mapSide > 0 ? 10 * s : 0
        let showInsideLogo = (config.logoMode != .off && config.logoPlacement == .insideCard && data.customLogo != nil)
        let logoDim: CGFloat = showInsideLogo ? (24 * s * CGFloat(config.logoScale)) : 0
        let rightExtra: CGFloat = mapSide > 0 ? (mapGap + mapSide) : 0
        let maxTextW = max(120, width - pad * 2 - rightExtra)

        let timeStr = config.showTime ? DateFormatters.formattedTime(data.date, showSeconds: config.showSeconds, use24Hour: config.use24Hour) : ""
        let dateOnlyStr = DateFormatters.formattedDate(data.date, includeWeekday: false)
        let weekdayStr = DateFormatters.vietnameseWeekday(data.date)

        let timeFont = UIFont.monospacedDigitSystemFont(ofSize: 38 * s, weight: .bold)
        let dateFont = UIFont.systemFont(ofSize: 13.2 * s, weight: .semibold)
        let weekFont = UIFont.systemFont(ofSize: 12.2 * s, weight: .medium)
        let metaFont = UIFont.systemFont(ofSize: 11.6 * s, weight: .medium)
        let footFont = UIFont.systemFont(ofSize: 10 * s, weight: .semibold)

        // Hàng đầu kiểu Timemark: [Logo?] [07:49]  |  27/12/2026
        //                                          |  Chủ Nhật
        var y = pad
        var topRowW: CGFloat = 0
        let timeSz = !timeStr.isEmpty ? measureText(timeStr, font: timeFont, width: maxTextW, maxLines: 1) : .zero
        let dateSz = config.showDate ? measureText(dateOnlyStr, font: dateFont, width: maxTextW, maxLines: 1) : .zero
        let weekSz = (config.showDate && config.showWeekday) ? measureText(weekdayStr, font: weekFont, width: maxTextW, maxLines: 1) : .zero
        let rightColW = max(dateSz.width, weekSz.width)

        let barW = 3.2 * s
        let barGap = 9 * s
        let logoGap = showInsideLogo ? (logoDim + 8 * s) : 0
        let topRowH = max(timeSz.height, dateSz.height + weekSz.height + 2 * s, logoDim)
        if !timeStr.isEmpty && config.showDate {
            topRowW = logoGap + timeSz.width + barGap + barW + barGap + rightColW
        } else if !timeStr.isEmpty {
            topRowW = logoGap + timeSz.width
        } else {
            topRowW = logoGap + rightColW
        }

        let headerTopY = y
        if topRowH > 0 {
            y += topRowH + 7 * s
        }

        var usedW = topRowW
        var metaRects: [(String, CGRect, UIColor)] = []
        for item in buildMetadataLines(data: data, config: config) {
            let sz = measureText(item.text, font: metaFont, width: maxTextW, maxLines: 3)
            usedW = max(usedW, sz.width)
            metaRects.append((item.text, CGRect(x: pad, y: y, width: maxTextW, height: sz.height), item.color))
            y += sz.height + 3 * s
        }

        let verifyText = config.customBadgeText.isEmpty ? "✓ NgọcTime • Thời gian thực" : "✓ \(config.customBadgeText)"
        var verifyRect = CGRect.zero
        if config.showVerifiedBadge {
            let sz = measureText(verifyText, font: footFont, width: maxTextW, maxLines: 1)
            usedW = max(usedW, sz.width)
            y += 2 * s
            verifyRect = CGRect(x: pad, y: y, width: maxTextW, height: sz.height)
            y += sz.height
        }

        let finalW = min(width, max(120 * s, ceil(pad + min(maxTextW, usedW + 2 * s) + rightExtra + pad)))
        let totalH = max(y + pad, mapSide + pad * 2)

        return drawCard(size: CGSize(width: finalW, height: totalH), renderScale: renderScale) { cg in
            // Timemark chuẩn gốc: nền trong suốt hoặc mờ nhẹ tự nhiên theo thanh trượt độ đậm nền
            if config.backgroundOpacity > 0.05 {
                let bgAlpha = min(0.58, config.backgroundOpacity * 0.72)
                let bgPath = UIBezierPath(roundedRect: CGRect(x: 0, y: 0, width: finalW, height: totalH), cornerRadius: 11 * s)
                UIColor.black.withAlphaComponent(CGFloat(bgAlpha)).setFill()
                bgPath.fill()
            }

            var curX = pad
            if showInsideLogo, let logo = data.customLogo {
                drawStyledLogo(logo, in: CGRect(x: curX, y: headerTopY + (topRowH - logoDim) / 2, width: logoDim, height: logoDim), shape: config.logoShape, cg: cg)
                curX += logoDim + 8 * s
            }

            if !timeStr.isEmpty {
                let tRect = CGRect(x: curX, y: headerTopY + (topRowH - timeSz.height) / 2, width: timeSz.width + 4, height: timeSz.height)
                drawShadowText(timeStr, in: tRect, font: timeFont, color: .white, s: s, maxLines: 1)
                curX += timeSz.width + barGap
            }

            if config.showDate {
                if !timeStr.isEmpty {
                    let barH = max(24 * s, topRowH - 8 * s)
                    let barRect = CGRect(x: curX, y: headerTopY + (topRowH - barH) / 2, width: barW, height: barH)
                    accent.setFill()
                    UIBezierPath(roundedRect: barRect, cornerRadius: barW / 2).fill()
                    curX += barW + barGap
                }
                let stackH = dateSz.height + (config.showWeekday ? weekSz.height + 2 * s : 0)
                let startY = headerTopY + (topRowH - stackH) / 2
                drawShadowText(dateOnlyStr, in: CGRect(x: curX, y: startY, width: rightColW + 6, height: dateSz.height), font: dateFont, color: .white, s: s, maxLines: 1)
                if config.showWeekday {
                    drawShadowText(weekdayStr, in: CGRect(x: curX, y: startY + dateSz.height + 2 * s, width: rightColW + 6, height: weekSz.height), font: weekFont, color: UIColor.white.withAlphaComponent(0.92), s: s, maxLines: 1)
                }
            }

            for (text, rect, color) in metaRects {
                drawShadowText(text, in: rect, font: metaFont, color: color, s: s, maxLines: 3)
            }
            if config.showVerifiedBadge {
                drawShadowText(verifyText, in: verifyRect, font: footFont, color: accent, s: s, maxLines: 1)
            }

            if mapSide > 0 {
                let mapRect = CGRect(x: finalW - pad - mapSide, y: (totalH - mapSide) / 2, width: mapSide, height: mapSide)
                drawMiniMapBox(data.mapSnapshot, in: mapRect, radius: 8 * s, accent: accent, s: s, cg: cg)
            }
        }
    }

    // MARK: - 0B. Thẻ Chấm Công Xanh (Corporate Blue – Nền sáng chữ đen dễ đọc tuyệt đối)

    private static func renderCorporateBlue(
        data: StampData,
        config: WatermarkConfig,
        width: CGFloat,
        s: CGFloat,
        renderScale: CGFloat
    ) -> UIImage {
        let primaryBlue = UIColor(red: 0.11, green: 0.42, blue: 0.98, alpha: 1.0)
        let pad = 11 * s
        let headerH = 32 * s
        let mapSide: CGFloat = (config.showMiniMap && data.hasValidLocation) ? 62 * s : 0
        let rightExtra: CGFloat = mapSide > 0 ? mapSide + 10 * s : 0
        let maxTextW = max(110, width - pad * 2 - rightExtra)

        let timeStr = DateFormatters.formattedTime(data.date, showSeconds: config.showSeconds, use24Hour: config.use24Hour)
        let dateStr = DateFormatters.formattedDate(data.date, includeWeekday: config.showWeekday)
        let shiftText = config.attendanceShiftLabel.isEmpty ? "CHẤM CÔNG" : config.attendanceShiftLabel.uppercased()

        let headerFont = UIFont.systemFont(ofSize: 12 * s, weight: .bold)
        let timeFont = UIFont.monospacedDigitSystemFont(ofSize: 22 * s, weight: .black)
        let bodyFont = UIFont.systemFont(ofSize: 11.2 * s, weight: .semibold)

        var y = headerH + 9 * s
        var usedW: CGFloat = 150 * s
        let dateSz = measureText(dateStr, font: UIFont.systemFont(ofSize: 12 * s, weight: .bold), width: maxTextW, maxLines: 1)
        usedW = max(usedW, dateSz.width)
        let dateRect = CGRect(x: pad, y: y, width: maxTextW, height: dateSz.height)
        y += dateSz.height + 4 * s

        var metaRects: [(String, CGRect)] = []
        for item in buildMetadataLines(data: data, config: config) {
            let sz = measureText(item.text, font: bodyFont, width: maxTextW, maxLines: 3)
            usedW = max(usedW, sz.width)
            metaRects.append((item.text, CGRect(x: pad, y: y, width: maxTextW, height: sz.height)))
            y += sz.height + 3 * s
        }

        let finalW = min(width, max(195 * s, ceil(pad + min(maxTextW, usedW + 4 * s) + rightExtra + pad)))
        let totalH = max(y + pad, headerH + mapSide + pad * 2)

        return drawCard(size: CGSize(width: finalW, height: totalH), renderScale: renderScale) { cg in
            let cardRect = CGRect(x: 0, y: 0, width: finalW, height: totalH)
            let path = UIBezierPath(roundedRect: cardRect, cornerRadius: 11 * s)
            UIColor.white.withAlphaComponent(0.92).setFill()
            path.fill()

            cg.saveGState()
            path.addClip()
            primaryBlue.setFill()
            cg.fill(CGRect(x: 0, y: 0, width: finalW, height: headerH))
            cg.restoreGState()

            let showLogo = (config.logoMode != .off && config.logoPlacement == .insideCard && data.customLogo != nil)
            let logoDim: CGFloat = showLogo ? 20 * s : 0
            if showLogo, let logo = data.customLogo {
                drawStyledLogo(logo, in: CGRect(x: pad, y: (headerH - logoDim) / 2, width: logoDim, height: logoDim), shape: config.logoShape, cg: cg)
            }
            let titleX = pad + (showLogo ? logoDim + 6 * s : 0)
            drawPlainText(shiftText, in: CGRect(x: titleX, y: 8 * s, width: max(50, finalW - titleX - 92 * s), height: 16 * s), font: headerFont, color: .white, maxLines: 1)
            drawPlainText(timeStr, in: CGRect(x: finalW - pad - 92 * s, y: 3 * s, width: 92 * s, height: 26 * s), font: timeFont, color: .white, alignment: .right, maxLines: 1)

            drawPlainText(dateStr, in: dateRect, font: UIFont.systemFont(ofSize: 12 * s, weight: .bold), color: primaryBlue, maxLines: 1)
            for (text, rect) in metaRects {
                drawPlainText(text, in: rect, font: bodyFont, color: UIColor(white: 0.12, alpha: 1.0), maxLines: 3)
            }
            if mapSide > 0 {
                let mapRect = CGRect(x: finalW - pad - mapSide, y: headerH + 9 * s, width: mapSide, height: mapSide)
                drawMiniMapBox(data.mapSnapshot, in: mapRect, radius: 7 * s, accent: primaryBlue, s: s, cg: cg)
            }
        }
    }

    // MARK: - 0C. Khung Leica Studio (Sang trọng • Chấm đỏ đặc trưng)

    private static func renderLeicaFrame(
        data: StampData,
        config: WatermarkConfig,
        width: CGFloat,
        s: CGFloat,
        renderScale: CGFloat
    ) -> UIImage {
        let pad = 12 * s
        let redDot = UIColor(red: 0.90, green: 0.14, blue: 0.18, alpha: 1.0)
        let maxTextW = width - pad * 2

        let timeStr = DateFormatters.formattedTime(data.date, showSeconds: config.showSeconds, use24Hour: config.use24Hour)
        let dateStr = DateFormatters.formattedDate(data.date, includeWeekday: config.showWeekday)
        let brandTitle = !config.projectName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? config.projectName : "NGỌCTIME STUDIO"

        let brandFont = UIFont.systemFont(ofSize: 11.5 * s, weight: .black)
        let timeFont = UIFont.monospacedDigitSystemFont(ofSize: 21 * s, weight: .bold)
        let metaFont = UIFont.systemFont(ofSize: 10.6 * s, weight: .medium)

        let showLogo = (config.logoMode != .off && config.logoPlacement == .insideCard && data.customLogo != nil)
        let logoDim: CGFloat = showLogo ? (24 * s * CGFloat(config.logoScale)) : 0

        var y = pad
        let topH = max(24 * s, logoDim)
        let brandSz = measureText(brandTitle.uppercased(), font: brandFont, width: maxTextW, maxLines: 1)
        let timeSz = measureText(timeStr, font: timeFont, width: maxTextW, maxLines: 1)
        var usedW = (showLogo ? logoDim + 8 * s : 0) + brandSz.width + 24 * s + timeSz.width
        y += topH + 6 * s

        let dateSz = measureText(dateStr, font: metaFont, width: maxTextW, maxLines: 1)
        usedW = max(usedW, dateSz.width)
        let dateRect = CGRect(x: pad, y: y, width: maxTextW, height: dateSz.height)
        y += dateSz.height + 3 * s

        var metaRects: [(String, CGRect)] = []
        for item in buildMetadataLines(data: data, config: config) {
            let sz = measureText(item.text, font: metaFont, width: maxTextW, maxLines: 2)
            usedW = max(usedW, sz.width)
            metaRects.append((item.text, CGRect(x: pad, y: y, width: maxTextW, height: sz.height)))
            y += sz.height + 2.5 * s
        }

        let finalW = min(width, max(190 * s, ceil(pad + min(maxTextW, usedW + 6 * s) + pad)))
        let totalH = y + pad

        return drawCard(size: CGSize(width: finalW, height: totalH), renderScale: renderScale) { cg in
            let cardRect = CGRect(x: 0, y: 0, width: finalW, height: totalH)
            let path = UIBezierPath(roundedRect: cardRect, cornerRadius: 8 * s)
            UIColor.white.withAlphaComponent(0.95).setFill()
            path.fill()

            var curX = pad
            if showLogo, let logo = data.customLogo {
                drawStyledLogo(logo, in: CGRect(x: curX, y: pad + (topH - logoDim) / 2, width: logoDim, height: logoDim), shape: config.logoShape, cg: cg)
                curX += logoDim + 8 * s
            }
            // Chấm đỏ Leica đặc trưng
            let dotD = 8.5 * s
            redDot.setFill()
            cg.fillEllipse(in: CGRect(x: curX, y: pad + (topH - dotD) / 2, width: dotD, height: dotD))
            curX += dotD + 6 * s

            drawPlainText(brandTitle.uppercased(), in: CGRect(x: curX, y: pad + (topH - 14 * s) / 2, width: max(40, finalW - curX - timeSz.width - pad - 8 * s), height: 15 * s), font: brandFont, color: .black, maxLines: 1)
            drawPlainText(timeStr, in: CGRect(x: finalW - pad - timeSz.width - 4 * s, y: pad + (topH - timeSz.height) / 2, width: timeSz.width + 4 * s, height: timeSz.height), font: timeFont, color: .black, alignment: .right, maxLines: 1)

            // Đường kẻ mảnh chia trên/dưới
            cg.setStrokeColor(UIColor.black.withAlphaComponent(0.14).cgColor)
            cg.setLineWidth(max(0.8, 1 * s))
            cg.move(to: CGPoint(x: pad, y: pad + topH + 2 * s))
            cg.addLine(to: CGPoint(x: finalW - pad, y: pad + topH + 2 * s))
            cg.strokePath()

            drawPlainText(dateStr, in: dateRect, font: metaFont, color: UIColor(white: 0.35, alpha: 1.0), maxLines: 1)
            for (text, rect) in metaRects {
                drawPlainText(text, in: rect, font: metaFont, color: UIColor(white: 0.16, alpha: 1.0), maxLines: 2)
            }
        }
    }

    // MARK: - 0D. Kính Mờ iOS (Liquid Glass Pill)

    private static func renderGlassPill(
        data: StampData,
        config: WatermarkConfig,
        width: CGFloat,
        s: CGFloat,
        renderScale: CGFloat
    ) -> UIImage {
        let accent = UIColor(hex: config.accentHex)
        let pad = 14 * s
        let showLogo = (config.logoMode != .off && config.logoPlacement == .insideCard && data.customLogo != nil)
        let logoDim: CGFloat = showLogo ? (30 * s * CGFloat(config.logoScale)) : 0
        let leftOffset = pad + (showLogo ? logoDim + 10 * s : 0)
        let maxTextW = max(110, width - leftOffset - pad)

        let timeStr = DateFormatters.formattedTime(data.date, showSeconds: config.showSeconds, use24Hour: config.use24Hour)
        let dateStr = DateFormatters.formattedDate(data.date, includeWeekday: config.showWeekday)
        let timeFont = UIFont.monospacedDigitSystemFont(ofSize: 28 * s, weight: .bold)
        let dateFont = UIFont.systemFont(ofSize: 12.5 * s, weight: .semibold)
        let metaFont = UIFont.systemFont(ofSize: 11.2 * s, weight: .medium)

        var y = pad
        var usedW: CGFloat = 0
        let timeSz = measureText(timeStr, font: timeFont, width: maxTextW, maxLines: 1)
        usedW = max(usedW, timeSz.width)
        let timeRect = CGRect(x: leftOffset, y: y, width: maxTextW, height: timeSz.height)
        y += timeSz.height + 2 * s

        let dateSz = measureText(dateStr, font: dateFont, width: maxTextW, maxLines: 1)
        usedW = max(usedW, dateSz.width)
        let dateRect = CGRect(x: leftOffset, y: y, width: maxTextW, height: dateSz.height)
        y += dateSz.height + 4 * s

        var metaRects: [(String, CGRect, UIColor)] = []
        for item in buildMetadataLines(data: data, config: config) {
            let sz = measureText(item.text, font: metaFont, width: maxTextW, maxLines: 3)
            usedW = max(usedW, sz.width)
            metaRects.append((item.text, CGRect(x: leftOffset, y: y, width: maxTextW, height: sz.height), item.color))
            y += sz.height + 2.5 * s
        }

        let finalW = min(width, max(130 * s, ceil(leftOffset + min(maxTextW, usedW + 4 * s) + pad)))
        let totalH = max(y + pad, logoDim + pad * 2)

        return drawCard(size: CGSize(width: finalW, height: totalH), renderScale: renderScale) { cg in
            let cardRect = CGRect(x: 0, y: 0, width: finalW, height: totalH)
            let path = UIBezierPath(roundedRect: cardRect, cornerRadius: 20 * s)
            UIColor(red: 0.08, green: 0.11, blue: 0.17, alpha: CGFloat(max(0.32, config.backgroundOpacity))).setFill()
            path.fill()
            UIColor.white.withAlphaComponent(0.32).setStroke()
            path.lineWidth = max(1, 1.2 * s)
            path.stroke()

            if showLogo, let logo = data.customLogo {
                drawStyledLogo(logo, in: CGRect(x: pad, y: (totalH - logoDim) / 2, width: logoDim, height: logoDim), shape: config.logoShape, cg: cg)
            }
            drawShadowText(timeStr, in: timeRect, font: timeFont, color: .white, s: s, maxLines: 1)
            drawShadowText(dateStr, in: dateRect, font: dateFont, color: accent, s: s, maxLines: 1)
            for (text, rect, color) in metaRects {
                drawShadowText(text, in: rect, font: metaFont, color: color, s: s, maxLines: 3)
            }
        }
    }

    // MARK: - 1. Timemark Khung Mờ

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

        let showInsideLogo = (config.logoMode != .off && config.logoPlacement == .insideCard && data.customLogo != nil)
        let logoSize: CGFloat = showInsideLogo ? (28 * s * CGFloat(config.logoScale)) : 0
        let rightExtra: CGFloat
        if mapSide > 0 {
            rightExtra = mapGap + mapSide
        } else if logoSize > 0 {
            rightExtra = 10 * s + logoSize
        } else {
            rightExtra = 0
        }

        let textLeft = pad + barW + 10 * s
        let textRight = width - pad - rightExtra
        let textWidth = max(100, textRight - textLeft)

        let lines = buildMetadataLines(data: data, config: config)
        let timeStr = config.showTime ? DateFormatters.formattedTime(data.date, showSeconds: config.showSeconds, use24Hour: config.use24Hour) : ""
        let dateStr = config.showDate ? DateFormatters.formattedDate(data.date, includeWeekday: config.showWeekday) : ""

        let timeFont = UIFont.monospacedDigitSystemFont(ofSize: 32 * s, weight: .heavy)
        let dateFont = UIFont.systemFont(ofSize: 13.5 * s, weight: .semibold)
        let metaFont = UIFont.systemFont(ofSize: 11.4 * s, weight: .medium)
        let badgeFont = UIFont.systemFont(ofSize: 10.2 * s, weight: .bold)

        var y: CGFloat = pad
        var usedTextW: CGFloat = 0
        var timeRect = CGRect.zero
        if !timeStr.isEmpty {
            let sz = measureText(timeStr, font: timeFont, width: textWidth, maxLines: 1)
            usedTextW = max(usedTextW, sz.width)
            timeRect = CGRect(x: textLeft, y: y, width: textWidth, height: sz.height)
            y += sz.height + 2 * s
        }
        var dateRect = CGRect.zero
        if !dateStr.isEmpty {
            let sz = measureText(dateStr, font: dateFont, width: textWidth, maxLines: 1)
            usedTextW = max(usedTextW, sz.width)
            dateRect = CGRect(x: textLeft, y: y, width: textWidth, height: sz.height)
            y += sz.height + 6 * s
        }

        var metaRects: [(String, CGRect, UIColor)] = []
        for item in lines {
            let sz = measureText(item.text, font: metaFont, width: textWidth, maxLines: 3)
            usedTextW = max(usedTextW, sz.width)
            metaRects.append((item.text, CGRect(x: textLeft, y: y, width: textWidth, height: sz.height), item.color))
            y += sz.height + 2.8 * s
        }

        var badgeRect = CGRect.zero
        let badgeText = config.customBadgeText.isEmpty ? "NgọcTime • Đã xác thực" : config.customBadgeText
        if config.showVerifiedBadge {
            let measured = measureText(badgeText, font: badgeFont, width: textWidth, maxLines: 1)
            let pillW = min(textWidth, measured.width + 16 * s)
            usedTextW = max(usedTextW, pillW)
            let h = measured.height + 6 * s
            y += 3 * s
            badgeRect = CGRect(x: textLeft, y: y, width: pillW, height: h)
            y += h
        }

        // Bỏ khoảng thừa phía sau chữ bằng cách co chiều rộng khung vừa khít nội dung thực tế
        let fittedTextW = max(60 * s, min(textWidth, usedTextW + 2 * s))
        let finalWidth = min(width, ceil(textLeft + fittedTextW + rightExtra + pad + 2 * s))
        let rightH = mapSide + (logoSize > 0 ? logoSize + (mapSide > 0 ? 8 * s : 0) : 0)
        let totalHeight = max(y + pad, rightH + pad * 2)

        return drawCard(size: CGSize(width: finalWidth, height: totalHeight), renderScale: renderScale) { cg in
            let cardRect = CGRect(x: 0, y: 0, width: finalWidth, height: totalHeight)
            if config.backgroundOpacity > 0.02 {
                let bgPath = UIBezierPath(roundedRect: cardRect, cornerRadius: 12 * s)
                UIColor.black.withAlphaComponent(CGFloat(config.backgroundOpacity)).setFill()
                bgPath.fill()
                UIColor.white.withAlphaComponent(0.14).setStroke()
                bgPath.lineWidth = max(1, 1 * s)
                bgPath.stroke()
            }

            accent.setFill()
            UIBezierPath(roundedRect: CGRect(x: pad, y: pad, width: barW, height: totalHeight - pad * 2), cornerRadius: barW / 2).fill()

            if !timeStr.isEmpty { drawShadowText(timeStr, in: timeRect, font: timeFont, color: .white, s: s, maxLines: 1) }
            if !dateStr.isEmpty { drawShadowText(dateStr, in: dateRect, font: dateFont, color: accent, s: s, maxLines: 1) }
            for (text, rect, color) in metaRects {
                drawShadowText(text, in: rect, font: metaFont, color: color, s: s, maxLines: 3)
            }
            if config.showVerifiedBadge {
                let pill = UIBezierPath(roundedRect: badgeRect, cornerRadius: badgeRect.height / 2)
                accent.withAlphaComponent(0.22).setFill()
                pill.fill()
                accent.withAlphaComponent(0.65).setStroke()
                pill.lineWidth = max(0.8, 1 * s)
                pill.stroke()
                drawShadowText(badgeText, in: badgeRect.insetBy(dx: 8 * s, dy: 3 * s), font: badgeFont, color: accent, s: s, maxLines: 1)
            }

            var rightY = pad
            if showInsideLogo, let logo = data.customLogo {
                drawStyledLogo(logo, in: CGRect(x: finalWidth - pad - logoSize, y: rightY, width: logoSize, height: logoSize), shape: config.logoShape, cg: cg)
                rightY += logoSize + 8 * s
            }
            if mapSide > 0 {
                let mapRect = CGRect(x: finalWidth - pad - mapSide, y: max(rightY, totalHeight - pad - mapSide), width: mapSide, height: mapSide)
                drawMiniMapBox(data.mapSnapshot, in: mapRect, radius: 8 * s, accent: accent, s: s, cg: cg)
            }
        }
    }

    // MARK: - 2. Chấm công Ca làm (Attendance Pro)

    private static func renderAttendancePro(
        data: StampData,
        config: WatermarkConfig,
        width: CGFloat,
        s: CGFloat,
        renderScale: CGFloat
    ) -> UIImage {
        let accent = UIColor(hex: config.accentHex)
        let pad = 12 * s
        let topBannerH = 30 * s
        let mapSide: CGFloat = (config.showMiniMap && data.hasValidLocation) ? 68 * s : 0
        let textWidth = max(100, width - pad * 2 - (mapSide > 0 ? mapSide + 10 * s : 0))

        let shiftText = config.attendanceShiftLabel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "VÀO CA" : config.attendanceShiftLabel.uppercased()
        let timeStr = DateFormatters.formattedTime(data.date, showSeconds: config.showSeconds, use24Hour: config.use24Hour)
        let dateStr = DateFormatters.formattedDate(data.date, includeWeekday: config.showWeekday)

        let timeFont = UIFont.monospacedDigitSystemFont(ofSize: 34 * s, weight: .black)
        let dateFont = UIFont.systemFont(ofSize: 13 * s, weight: .bold)
        let metaFont = UIFont.systemFont(ofSize: 11.4 * s, weight: .medium)

        var y = topBannerH + 10 * s
        var usedTextW: CGFloat = 0
        let timeSz = measureText(timeStr, font: timeFont, width: textWidth, maxLines: 1)
        usedTextW = max(usedTextW, timeSz.width)
        let timeRect = CGRect(x: pad, y: y, width: textWidth, height: timeSz.height)
        y += timeSz.height + 2 * s

        let dateSz = measureText(dateStr, font: dateFont, width: textWidth, maxLines: 1)
        usedTextW = max(usedTextW, dateSz.width)
        let dateRect = CGRect(x: pad, y: y, width: textWidth, height: dateSz.height)
        y += dateSz.height + 6 * s

        var metaRects: [(String, CGRect, UIColor)] = []
        for item in buildMetadataLines(data: data, config: config) {
            let sz = measureText(item.text, font: metaFont, width: textWidth, maxLines: 3)
            usedTextW = max(usedTextW, sz.width)
            metaRects.append((item.text, CGRect(x: pad, y: y, width: textWidth, height: sz.height), item.color))
            y += sz.height + 2.8 * s
        }

        let bannerLeft = config.projectName.isEmpty ? "CHẤM CÔNG • \(shiftText)" : "\(config.projectName.uppercased()) • \(shiftText)"
        let bannerMinW = measureText(bannerLeft, font: UIFont.systemFont(ofSize: 12 * s, weight: .black), width: width, maxLines: 1).width + 86 * s
        let rightExtra: CGFloat = mapSide > 0 ? mapSide + 10 * s : 0
        let finalWidth = min(width, max(bannerMinW + pad * 2, ceil(pad + usedTextW + rightExtra + pad + 4 * s)))
        let totalHeight = max(y + pad, topBannerH + mapSide + pad * 2)

        return drawCard(size: CGSize(width: finalWidth, height: totalHeight), renderScale: renderScale) { cg in
            let cardRect = CGRect(x: 0, y: 0, width: finalWidth, height: totalHeight)
            let bgPath = UIBezierPath(roundedRect: cardRect, cornerRadius: 12 * s)
            UIColor(red: 0.06, green: 0.10, blue: 0.18, alpha: CGFloat(max(0.45, config.backgroundOpacity))).setFill()
            bgPath.fill()

            cg.saveGState()
            bgPath.addClip()
            accent.setFill()
            cg.fill(CGRect(x: 0, y: 0, width: finalWidth, height: topBannerH))
            cg.restoreGState()

            drawPlainText(bannerLeft, in: CGRect(x: pad, y: 7 * s, width: max(60, finalWidth - pad * 2 - 74 * s), height: 17 * s), font: UIFont.systemFont(ofSize: 12 * s, weight: .black), color: .black, maxLines: 1)
            drawPlainText(data.verificationCode, in: CGRect(x: finalWidth - pad - 72 * s, y: 8 * s, width: 72 * s, height: 15 * s), font: UIFont.monospacedSystemFont(ofSize: 10 * s, weight: .bold), color: UIColor.black.withAlphaComponent(0.75), alignment: .right, maxLines: 1)

            drawShadowText(timeStr, in: timeRect, font: timeFont, color: .white, s: s, maxLines: 1)
            drawShadowText(dateStr, in: dateRect, font: dateFont, color: accent, s: s, maxLines: 1)
            for (text, rect, color) in metaRects {
                drawShadowText(text, in: rect, font: metaFont, color: color, s: s, maxLines: 3)
            }
            if mapSide > 0 {
                let mapRect = CGRect(x: finalWidth - pad - mapSide, y: topBannerH + 10 * s, width: mapSide, height: mapSide)
                drawMiniMapBox(data.mapSnapshot, in: mapRect, radius: 8 * s, accent: accent, s: s, cg: cg)
            }
        }
    }

    // MARK: - 3. Báo cáo Công trường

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
        let textWidth = max(100, width - pad * 2 - (mapSide > 0 ? mapSide + 10 * s : 0))

        let headerFont = UIFont.systemFont(ofSize: 11.8 * s, weight: .bold)
        let timeFont = UIFont.monospacedDigitSystemFont(ofSize: 21 * s, weight: .bold)
        let metaFont = UIFont.systemFont(ofSize: 11.2 * s, weight: .medium)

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

        var metaRects: [(String, CGRect, UIColor)] = []
        for item in buildMetadataLines(data: data, config: config) {
            let h = measureText(item.text, font: metaFont, width: textWidth, maxLines: 3).height
            metaRects.append((item.text, CGRect(x: pad, y: y, width: textWidth, height: h), item.color))
            y += h + 2.8 * s
        }

        let totalHeight = max(y + pad, headerH + mapSide + pad * 2)

        return drawCard(size: CGSize(width: width, height: totalHeight), renderScale: renderScale) { cg in
            let cardRect = CGRect(x: 0, y: 0, width: width, height: totalHeight)
            let bgPath = UIBezierPath(roundedRect: cardRect, cornerRadius: 10 * s)
            UIColor.black.withAlphaComponent(CGFloat(max(0.38, config.backgroundOpacity))).setFill()
            bgPath.fill()

            cg.saveGState()
            bgPath.addClip()
            accent.setFill()
            cg.fill(CGRect(x: 0, y: 0, width: width, height: headerH))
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
            drawPlainText(titleText, in: CGRect(x: titleX, y: (headerH - 15 * s) / 2, width: titleWidth, height: 16 * s), font: headerFont, color: .black, maxLines: 1)
            drawPlainText(data.verificationCode, in: CGRect(x: width - pad - 76 * s, y: (headerH - 14 * s) / 2, width: 76 * s, height: 15 * s), font: UIFont.monospacedSystemFont(ofSize: 10.5 * s, weight: .bold), color: UIColor.black.withAlphaComponent(0.75), alignment: .right, maxLines: 1)

            if !timeLine.isEmpty { drawShadowText(timeLine, in: timeRect, font: timeFont, color: .white, s: s, maxLines: 2) }
            for (text, rect, color) in metaRects {
                drawShadowText(text, in: rect, font: metaFont, color: color, s: s, maxLines: 3)
            }
            if mapSide > 0 {
                let mapRect = CGRect(x: width - pad - mapSide, y: headerH + 9 * s, width: mapSide, height: mapSide)
                drawMiniMapBox(data.mapSnapshot, in: mapRect, radius: 6 * s, accent: accent, s: s, cg: cg)
            }
        }
    }

    // MARK: - 4. Bảng Nghiệm thu (Inspection Grid 2 cột)

    private static func renderInspectionGrid(
        data: StampData,
        config: WatermarkConfig,
        width: CGFloat,
        s: CGFloat,
        renderScale: CGFloat
    ) -> UIImage {
        let accent = UIColor(hex: config.accentHex)
        let pad = 9 * s
        let headerH = 26 * s
        let labelColW = 86 * s
        let valueColW = max(100, width - pad * 2 - labelColW - 8 * s)

        var rows: [(String, String)] = []
        if config.showTime || config.showDate {
            let t = [
                config.showTime ? DateFormatters.formattedTime(data.date, showSeconds: config.showSeconds, use24Hour: config.use24Hour) : nil,
                config.showDate ? DateFormatters.formattedDate(data.date, includeWeekday: config.showWeekday) : nil
            ].compactMap { $0 }.joined(separator: " • ")
            rows.append(("THỜI GIAN", t))
        }
        if config.showAddress && !data.address.isEmpty {
            rows.append(("ĐỊA CHỈ", data.address))
        }
        if config.showCoordinates {
            rows.append(("TỌA ĐỘ", data.coordinatesText))
        }
        if config.showWeather, let w = data.weatherText, !w.isEmpty {
            rows.append(("THỜI TIẾT", w))
        }
        if config.showCompass, let c = data.compassText {
            rows.append(("LA BÀN", c))
        }
        if config.showProjectName && !config.projectName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            rows.append(("HẠNG MỤC", config.projectName))
        }
        if config.showPersonName && !config.personName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            rows.append(("PHỤ TRÁCH", config.personName))
        }
        if config.showNote && !config.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            rows.append(("GHI CHÚ", config.note))
        }

        let labelFont = UIFont.systemFont(ofSize: 9.8 * s, weight: .bold)
        let valFont = UIFont.systemFont(ofSize: 10.8 * s, weight: .semibold)

        var rowHeights: [CGFloat] = []
        var totalRowsH: CGFloat = 0
        for (_, val) in rows {
            let h = max(18 * s, measureText(val, font: valFont, width: valueColW, maxLines: 3).height + 8 * s)
            rowHeights.append(h)
            totalRowsH += h
        }
        let totalHeight = headerH + totalRowsH + 6 * s

        return drawCard(size: CGSize(width: width, height: totalHeight), renderScale: renderScale) { cg in
            let cardRect = CGRect(x: 0, y: 0, width: width, height: totalHeight)
            let path = UIBezierPath(roundedRect: cardRect, cornerRadius: 8 * s)
            UIColor.black.withAlphaComponent(CGFloat(max(0.55, config.backgroundOpacity))).setFill()
            path.fill()
            accent.withAlphaComponent(0.75).setStroke()
            path.lineWidth = max(1, 1.4 * s)
            path.stroke()

            cg.saveGState()
            path.addClip()
            accent.setFill()
            cg.fill(CGRect(x: 0, y: 0, width: width, height: headerH))
            cg.restoreGState()

            let head = config.projectName.isEmpty ? "BIÊN BẢN NGHIỆM THU • \(data.verificationCode)" : "\(config.projectName.uppercased()) • \(data.verificationCode)"
            drawPlainText(head, in: CGRect(x: pad, y: 6 * s, width: width - pad * 2, height: 15 * s), font: UIFont.systemFont(ofSize: 11 * s, weight: .black), color: .black, maxLines: 1)

            var y = headerH
            for (idx, row) in rows.enumerated() {
                let rh = rowHeights[idx]
                if idx > 0 {
                    cg.setStrokeColor(UIColor.white.withAlphaComponent(0.18).cgColor)
                    cg.setLineWidth(max(0.6, 0.8 * s))
                    cg.move(to: CGPoint(x: 0, y: y))
                    cg.addLine(to: CGPoint(x: width, y: y))
                    cg.strokePath()
                }
                drawPlainText(row.0, in: CGRect(x: pad, y: y + 4 * s, width: labelColW, height: rh - 6 * s), font: labelFont, color: accent, maxLines: 1)
                cg.setStrokeColor(UIColor.white.withAlphaComponent(0.18).cgColor)
                cg.setLineWidth(max(0.6, 0.8 * s))
                cg.move(to: CGPoint(x: pad + labelColW, y: y))
                cg.addLine(to: CGPoint(x: pad + labelColW, y: y + rh))
                cg.strokePath()
                drawShadowText(row.1, in: CGRect(x: pad + labelColW + 6 * s, y: y + 4 * s, width: valueColW, height: rh - 6 * s), font: valFont, color: .white, s: s, maxLines: 3)
                y += rh
            }
        }
    }

    // MARK: - 5. Giao hàng / Check-in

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
        let textWidth = max(100, width - pad * 2 - (mapSide > 0 ? mapSide + 10 * s : 0))

        let pillFont = UIFont.systemFont(ofSize: 10.8 * s, weight: .heavy)
        let timeFont = UIFont.monospacedDigitSystemFont(ofSize: 28 * s, weight: .heavy)
        let dateFont = UIFont.systemFont(ofSize: 13 * s, weight: .semibold)
        let metaFont = UIFont.systemFont(ofSize: 11.2 * s, weight: .medium)

        var y = pad
        var usedTextW: CGFloat = 0
        let badgeTitle = config.customBadgeText.isEmpty ? "CHECK-IN THÀNH CÔNG" : config.customBadgeText.uppercased()
        let pillW = min(textWidth, measureText(badgeTitle, font: pillFont, width: textWidth, maxLines: 1).width + 18 * s)
        let pillRect = CGRect(x: pad, y: y, width: pillW, height: 22 * s)
        if config.showVerifiedBadge {
            usedTextW = max(usedTextW, pillW)
            y += 28 * s
        }

        let timeStr = config.showTime ? DateFormatters.formattedTime(data.date, showSeconds: config.showSeconds, use24Hour: config.use24Hour) : ""
        var timeRect = CGRect.zero
        if !timeStr.isEmpty {
            let sz = measureText(timeStr, font: timeFont, width: textWidth, maxLines: 1)
            usedTextW = max(usedTextW, sz.width)
            timeRect = CGRect(x: pad, y: y, width: textWidth, height: sz.height)
            y += sz.height + 2 * s
        }

        let dateStr = config.showDate ? DateFormatters.formattedDate(data.date, includeWeekday: config.showWeekday) : ""
        var dateRect = CGRect.zero
        if !dateStr.isEmpty {
            let sz = measureText(dateStr, font: dateFont, width: textWidth, maxLines: 1)
            usedTextW = max(usedTextW, sz.width)
            dateRect = CGRect(x: pad, y: y, width: textWidth, height: sz.height)
            y += sz.height + 5 * s
        }

        var metaRects: [(String, CGRect, UIColor)] = []
        for item in buildMetadataLines(data: data, config: config) {
            let sz = measureText(item.text, font: metaFont, width: textWidth, maxLines: 3)
            usedTextW = max(usedTextW, sz.width)
            metaRects.append((item.text, CGRect(x: pad, y: y, width: textWidth, height: sz.height), item.color))
            y += sz.height + 2.8 * s
        }

        let codeText = "Mã xác thực: \(data.verificationCode)"
        let codeFont = UIFont.monospacedSystemFont(ofSize: 10.2 * s, weight: .semibold)
        let codeSz = measureText(codeText, font: codeFont, width: textWidth, maxLines: 1)
        usedTextW = max(usedTextW, codeSz.width)
        let codeRect = CGRect(x: pad, y: y + 2 * s, width: textWidth, height: codeSz.height)
        y += codeSz.height + 2 * s

        let rightExtra: CGFloat = mapSide > 0 ? mapSide + 10 * s : 0
        let finalWidth = min(width, max(140 * s, ceil(pad + usedTextW + rightExtra + pad + 4 * s)))
        let totalHeight = max(y + pad, mapSide + pad * 2)

        return drawCard(size: CGSize(width: finalWidth, height: totalHeight), renderScale: renderScale) { cg in
            let cardRect = CGRect(x: 0, y: 0, width: finalWidth, height: totalHeight)
            let bgPath = UIBezierPath(roundedRect: cardRect, cornerRadius: 14 * s)
            UIColor(red: 0.05, green: 0.08, blue: 0.14, alpha: CGFloat(max(0.32, config.backgroundOpacity))).setFill()
            bgPath.fill()
            accent.withAlphaComponent(0.55).setStroke()
            bgPath.lineWidth = max(1, 1.3 * s)
            bgPath.stroke()

            if config.showVerifiedBadge {
                accent.setFill()
                UIBezierPath(roundedRect: pillRect, cornerRadius: 11 * s).fill()
                drawPlainText(badgeTitle, in: pillRect.insetBy(dx: 9 * s, dy: 4 * s), font: pillFont, color: .black, maxLines: 1)
            }
            if !timeStr.isEmpty { drawShadowText(timeStr, in: timeRect, font: timeFont, color: .white, s: s, maxLines: 1) }
            if !dateStr.isEmpty { drawShadowText(dateStr, in: dateRect, font: dateFont, color: accent, s: s, maxLines: 1) }
            for (text, rect, color) in metaRects {
                drawShadowText(text, in: rect, font: metaFont, color: color, s: s, maxLines: 3)
            }
            drawShadowText(codeText, in: codeRect, font: codeFont, color: UIColor.white.withAlphaComponent(0.75), s: s, maxLines: 1)

            if mapSide > 0 {
                let mapRect = CGRect(x: finalWidth - pad - mapSide, y: pad, width: mapSide, height: mapSide)
                drawMiniMapBox(data.mapSnapshot, in: mapRect, radius: 10 * s, accent: accent, s: s, cg: cg)
            }
        }
    }

    // MARK: - 6. Thẻ Giao vận (Logistics Badge)

    private static func renderLogisticsBadge(
        data: StampData,
        config: WatermarkConfig,
        width: CGFloat,
        s: CGFloat,
        renderScale: CGFloat
    ) -> UIImage {
        let accent = UIColor(hex: config.accentHex)
        let pad = 11 * s
        let textWidth = width - pad * 2
        let timeStr = DateFormatters.formattedTime(data.date, showSeconds: config.showSeconds, use24Hour: config.use24Hour)
        let dateStr = DateFormatters.formattedDate(data.date, includeWeekday: config.showWeekday)

        let headFont = UIFont.systemFont(ofSize: 11 * s, weight: .black)
        let timeFont = UIFont.monospacedDigitSystemFont(ofSize: 26 * s, weight: .heavy)
        let metaFont = UIFont.systemFont(ofSize: 11.2 * s, weight: .medium)

        var y = pad
        let headerH = 22 * s
        y += headerH + 6 * s

        let timeH = measureText(timeStr, font: timeFont, width: textWidth, maxLines: 1).height
        let timeRect = CGRect(x: pad, y: y, width: 150 * s, height: timeH)
        let dateRect = CGRect(x: pad + 148 * s, y: y + 7 * s, width: max(60, textWidth - 148 * s), height: 18 * s)
        y += timeH + 5 * s

        var metaRects: [(String, CGRect, UIColor)] = []
        for item in buildMetadataLines(data: data, config: config) {
            let h = measureText(item.text, font: metaFont, width: textWidth, maxLines: 3).height
            metaRects.append((item.text, CGRect(x: pad, y: y, width: textWidth, height: h), item.color))
            y += h + 2.8 * s
        }

        let totalHeight = y + pad
        return drawCard(size: CGSize(width: width, height: totalHeight), renderScale: renderScale) { cg in
            let cardRect = CGRect(x: 0, y: 0, width: width, height: totalHeight)
            let path = UIBezierPath(roundedRect: cardRect, cornerRadius: 10 * s)
            UIColor.black.withAlphaComponent(CGFloat(max(0.45, config.backgroundOpacity))).setFill()
            path.fill()
            accent.setStroke()
            path.lineWidth = max(1.2, 2.0 * s)
            path.stroke()

            let tagRect = CGRect(x: pad, y: pad, width: min(textWidth, 165 * s), height: headerH)
            accent.setFill()
            UIBezierPath(roundedRect: tagRect, cornerRadius: 5 * s).fill()
            let tagText = config.projectName.isEmpty ? "📦 GIAO NHẬN HÀNG" : "📦 \(config.projectName.uppercased())"
            drawPlainText(tagText, in: tagRect.insetBy(dx: 8 * s, dy: 4 * s), font: headFont, color: .black, maxLines: 1)

            drawPlainText(data.verificationCode, in: CGRect(x: width - pad - 88 * s, y: pad + 4 * s, width: 88 * s, height: 15 * s), font: UIFont.monospacedSystemFont(ofSize: 10.5 * s, weight: .bold), color: accent, alignment: .right, maxLines: 1)

            cg.setStrokeColor(UIColor.white.withAlphaComponent(0.22).cgColor)
            cg.setLineWidth(max(0.8, 1 * s))
            cg.move(to: CGPoint(x: pad, y: pad + headerH + 3 * s))
            cg.addLine(to: CGPoint(x: width - pad, y: pad + headerH + 3 * s))
            cg.strokePath()

            drawShadowText(timeStr, in: timeRect, font: timeFont, color: .white, s: s, maxLines: 1)
            drawShadowText(dateStr, in: dateRect, font: UIFont.systemFont(ofSize: 11.8 * s, weight: .semibold), color: accent, s: s, alignment: .right, maxLines: 1)
            for (text, rect, color) in metaRects {
                drawShadowText(text, in: rect, font: metaFont, color: color, s: s, maxLines: 3)
            }
        }
    }

    // MARK: - 7. Thẻ Bản đồ lớn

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
        let textLeft = pad + (mapSide > 0 ? mapSide + 10 * s : 0)
        let textWidth = max(100, width - textLeft - pad)

        let timeFont = UIFont.monospacedDigitSystemFont(ofSize: 25 * s, weight: .bold)
        let dateFont = UIFont.systemFont(ofSize: 12.2 * s, weight: .semibold)
        let metaFont = UIFont.systemFont(ofSize: 11 * s, weight: .medium)

        var y = pad
        var usedTextW: CGFloat = 0
        let timeStr = config.showTime ? DateFormatters.formattedTime(data.date, showSeconds: config.showSeconds, use24Hour: config.use24Hour) : ""
        var timeRect = CGRect.zero
        if !timeStr.isEmpty {
            let sz = measureText(timeStr, font: timeFont, width: textWidth, maxLines: 1)
            usedTextW = max(usedTextW, sz.width)
            timeRect = CGRect(x: textLeft, y: y, width: textWidth, height: sz.height)
            y += sz.height + 2 * s
        }

        let dateStr = config.showDate ? DateFormatters.formattedDate(data.date, includeWeekday: config.showWeekday) : ""
        var dateRect = CGRect.zero
        if !dateStr.isEmpty {
            let sz = measureText(dateStr, font: dateFont, width: textWidth, maxLines: 1)
            usedTextW = max(usedTextW, sz.width)
            dateRect = CGRect(x: textLeft, y: y, width: textWidth, height: sz.height)
            y += sz.height + 5 * s
        }

        var metaRects: [(String, CGRect, UIColor)] = []
        for item in buildMetadataLines(data: data, config: config) {
            let sz = measureText(item.text, font: metaFont, width: textWidth, maxLines: 3)
            usedTextW = max(usedTextW, sz.width)
            metaRects.append((item.text, CGRect(x: textLeft, y: y, width: textWidth, height: sz.height), item.color))
            y += sz.height + 2.6 * s
        }

        let finalWidth = min(width, max(120 * s, ceil(textLeft + usedTextW + pad + 4 * s)))
        let totalHeight = max(y + pad, mapSide + pad * 2)

        return drawCard(size: CGSize(width: finalWidth, height: totalHeight), renderScale: renderScale) { cg in
            let cardRect = CGRect(x: 0, y: 0, width: finalWidth, height: totalHeight)
            let bgPath = UIBezierPath(roundedRect: cardRect, cornerRadius: 12 * s)
            UIColor.black.withAlphaComponent(CGFloat(max(0.32, config.backgroundOpacity))).setFill()
            bgPath.fill()
            UIColor.white.withAlphaComponent(0.18).setStroke()
            bgPath.lineWidth = max(1, 1 * s)
            bgPath.stroke()

            if mapSide > 0 {
                let mapRect = CGRect(x: pad, y: (totalHeight - mapSide) / 2, width: mapSide, height: mapSide)
                drawMiniMapBox(data.mapSnapshot, in: mapRect, radius: 9 * s, accent: accent, s: s, cg: cg)
            }
            if !timeStr.isEmpty { drawShadowText(timeStr, in: timeRect, font: timeFont, color: .white, s: s, maxLines: 1) }
            if !dateStr.isEmpty { drawShadowText(dateStr, in: dateRect, font: dateFont, color: accent, s: s, maxLines: 1) }
            for (text, rect, color) in metaRects {
                drawShadowText(text, in: rect, font: metaFont, color: color, s: s, maxLines: 3)
            }
        }
    }

    // MARK: - 8. La bàn & Tọa độ (Compass Radar Vector)

    private static func renderCompassRadar(
        data: StampData,
        config: WatermarkConfig,
        width: CGFloat,
        s: CGFloat,
        renderScale: CGFloat
    ) -> UIImage {
        let accent = UIColor(hex: config.accentHex)
        let pad = 12 * s
        let dialSize = 78 * s
        let textLeft = pad + dialSize + 12 * s
        let textWidth = max(100, width - textLeft - pad)

        let heading = data.headingDegrees ?? config.manualHeadingDegrees
        let timeStr = DateFormatters.formattedTime(data.date, showSeconds: config.showSeconds, use24Hour: config.use24Hour)
        let dateStr = DateFormatters.formattedDate(data.date, includeWeekday: config.showWeekday)

        let timeFont = UIFont.monospacedDigitSystemFont(ofSize: 22 * s, weight: .heavy)
        let headFont = UIFont.systemFont(ofSize: 13.5 * s, weight: .bold)
        let metaFont = UIFont.systemFont(ofSize: 11 * s, weight: .medium)

        var y = pad
        var usedTextW: CGFloat = 0
        let timeSz = measureText(timeStr, font: timeFont, width: textWidth, maxLines: 1)
        usedTextW = max(usedTextW, timeSz.width)
        let timeRect = CGRect(x: textLeft, y: y, width: textWidth, height: timeSz.height)
        y += timeSz.height + 2 * s

        let headingLabel = "Hướng: \(String(format: "%.0f° %@", heading, StampData.cardinalLabel(for: heading)))"
        let headSz = measureText(headingLabel, font: headFont, width: textWidth, maxLines: 1)
        usedTextW = max(usedTextW, headSz.width)
        let headRect = CGRect(x: textLeft, y: y, width: textWidth, height: headSz.height)
        y += headSz.height + 4 * s

        let dateSz = measureText(dateStr, font: metaFont, width: textWidth, maxLines: 1)
        usedTextW = max(usedTextW, dateSz.width)
        let dateRect = CGRect(x: textLeft, y: y, width: textWidth, height: dateSz.height)
        y += dateSz.height + 4 * s

        var metaRects: [(String, CGRect, UIColor)] = []
        for item in buildMetadataLines(data: data, config: config, skipCompassLine: true) {
            let sz = measureText(item.text, font: metaFont, width: textWidth, maxLines: 3)
            usedTextW = max(usedTextW, sz.width)
            metaRects.append((item.text, CGRect(x: textLeft, y: y, width: textWidth, height: sz.height), item.color))
            y += sz.height + 2.5 * s
        }

        let finalWidth = min(width, ceil(textLeft + usedTextW + pad + 4 * s))
        let totalHeight = max(y + pad, dialSize + pad * 2)

        return drawCard(size: CGSize(width: finalWidth, height: totalHeight), renderScale: renderScale) { cg in
            let cardRect = CGRect(x: 0, y: 0, width: finalWidth, height: totalHeight)
            let path = UIBezierPath(roundedRect: cardRect, cornerRadius: 14 * s)
            UIColor(red: 0.05, green: 0.09, blue: 0.16, alpha: CGFloat(max(0.45, config.backgroundOpacity))).setFill()
            path.fill()
            accent.withAlphaComponent(0.5).setStroke()
            path.lineWidth = max(1, 1.3 * s)
            path.stroke()

            let dialRect = CGRect(x: pad, y: (totalHeight - dialSize) / 2, width: dialSize, height: dialSize)
            drawCompassDial(headingDegrees: heading, in: dialRect, accent: accent, s: s, cg: cg)

            drawShadowText(timeStr, in: timeRect, font: timeFont, color: .white, s: s, maxLines: 1)
            drawShadowText(headingLabel, in: headRect, font: headFont, color: accent, s: s, maxLines: 1)
            drawShadowText(dateStr, in: dateRect, font: metaFont, color: UIColor.white.withAlphaComponent(0.86), s: s, maxLines: 1)
            for (text, rect, color) in metaRects {
                drawShadowText(text, in: rect, font: metaFont, color: color, s: s, maxLines: 3)
            }
        }
    }

    // MARK: - 9. Du lịch Check-in (Travel Postcard)

    private static func renderTravelPostcard(
        data: StampData,
        config: WatermarkConfig,
        width: CGFloat,
        s: CGFloat,
        renderScale: CGFloat
    ) -> UIImage {
        let accent = UIColor(hex: config.accentHex)
        let pad = 12 * s
        let textWidth = width - pad * 2

        let cityTitle = !config.projectName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? config.projectName
            : (data.address.components(separatedBy: ",").last?.trimmingCharacters(in: .whitespacesAndNewlines) ?? data.address)
        let tempText = data.temperatureC.map { "\(data.weatherSymbol ?? "☀️") \(Int($0.rounded()))°" } ?? (data.weatherSymbol ?? "📍")
        let dateStr = DateFormatters.formattedDate(data.date, includeWeekday: true)
        let timeStr = DateFormatters.formattedTime(data.date, showSeconds: false, use24Hour: config.use24Hour)

        let titleFont = UIFont.systemFont(ofSize: 22 * s, weight: .heavy)
        let subFont = UIFont.systemFont(ofSize: 12.2 * s, weight: .medium)
        let tempFont = UIFont.monospacedDigitSystemFont(ofSize: 24 * s, weight: .bold)

        var y = pad
        let titleW = max(100, textWidth - 78 * s)
        let titleH = measureText(cityTitle, font: titleFont, width: titleW, maxLines: 2).height
        let titleRect = CGRect(x: pad, y: y, width: titleW, height: titleH)
        let tempRect = CGRect(x: width - pad - 76 * s, y: y, width: 76 * s, height: 30 * s)
        y += max(titleH, 30 * s) + 5 * s

        let dateLine = "\(dateStr)  •  \(timeStr)"
        let dateH = measureText(dateLine, font: subFont, width: textWidth, maxLines: 1).height
        let dateRect = CGRect(x: pad, y: y, width: textWidth, height: dateH)
        y += dateH + 4 * s

        var addrRect = CGRect.zero
        if config.showAddress && !data.address.isEmpty {
            let h = measureText(data.address, font: subFont, width: textWidth, maxLines: 2).height
            addrRect = CGRect(x: pad, y: y, width: textWidth, height: h)
            y += h + 3 * s
        }

        var noteRect = CGRect.zero
        if config.showNote && !config.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let h = measureText("“\(config.note)”", font: UIFont.italicSystemFont(ofSize: 11.6 * s), width: textWidth, maxLines: 2).height
            noteRect = CGRect(x: pad, y: y, width: textWidth, height: h)
            y += h + 2 * s
        }

        let totalHeight = y + pad
        return drawCard(size: CGSize(width: width, height: totalHeight), renderScale: renderScale) { cg in
            let cardRect = CGRect(x: 0, y: 0, width: width, height: totalHeight)
            if config.backgroundOpacity > 0.02 {
                let path = UIBezierPath(roundedRect: cardRect, cornerRadius: 16 * s)
                UIColor.black.withAlphaComponent(CGFloat(min(0.65, config.backgroundOpacity))).setFill()
                path.fill()
            }
            // Gạch nhấn nhỏ phía trên
            accent.setFill()
            cg.fill(CGRect(x: pad, y: 0, width: 48 * s, height: 3.5 * s))

            drawShadowText(cityTitle, in: titleRect, font: titleFont, color: .white, s: s, maxLines: 2)
            drawShadowText(tempText, in: tempRect, font: tempFont, color: accent, s: s, alignment: .right, maxLines: 1)
            drawShadowText(dateLine, in: dateRect, font: subFont, color: accent, s: s, maxLines: 1)
            if addrRect != .zero {
                drawShadowText(data.address, in: addrRect, font: subFont, color: UIColor.white.withAlphaComponent(0.92), s: s, maxLines: 2)
            }
            if noteRect != .zero {
                drawShadowText("“\(config.note)”", in: noteRect, font: UIFont.italicSystemFont(ofSize: 11.6 * s), color: UIColor.white.withAlphaComponent(0.85), s: s, maxLines: 2)
            }
        }
    }

    // MARK: - 10. Tối giản không khung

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
        let metaFont = UIFont.systemFont(ofSize: 11.8 * s, weight: .medium)

        var y = pad
        var usedTextW: CGFloat = 0
        let timeStr = config.showTime ? DateFormatters.formattedTime(data.date, showSeconds: config.showSeconds, use24Hour: config.use24Hour) : ""
        var timeRect = CGRect.zero
        if !timeStr.isEmpty {
            let sz = measureText(timeStr, font: timeFont, width: textWidth, maxLines: 1)
            usedTextW = max(usedTextW, sz.width)
            timeRect = CGRect(x: pad, y: y, width: textWidth, height: sz.height)
            y += sz.height + 2 * s
        }

        let dateStr = config.showDate ? DateFormatters.formattedDate(data.date, includeWeekday: config.showWeekday) : ""
        var dateRect = CGRect.zero
        if !dateStr.isEmpty {
            let sz = measureText(dateStr, font: dateFont, width: textWidth, maxLines: 1)
            usedTextW = max(usedTextW, sz.width)
            dateRect = CGRect(x: pad, y: y, width: textWidth, height: sz.height)
            y += sz.height + 4 * s
        }

        var metaRects: [(String, CGRect, UIColor)] = []
        for item in buildMetadataLines(data: data, config: config) {
            let sz = measureText(item.text, font: metaFont, width: textWidth, maxLines: 3)
            usedTextW = max(usedTextW, sz.width)
            metaRects.append((item.text, CGRect(x: pad, y: y, width: textWidth, height: sz.height), item.color))
            y += sz.height + 2.5 * s
        }

        let finalWidth = min(width, max(80 * s, ceil(pad + usedTextW + pad + 2 * s)))
        let totalHeight = y + pad
        return drawCard(size: CGSize(width: finalWidth, height: totalHeight), renderScale: renderScale) { _ in
            if !timeStr.isEmpty { drawShadowText(timeStr, in: timeRect, font: timeFont, color: .white, s: s, maxLines: 1) }
            if !dateStr.isEmpty { drawShadowText(dateStr, in: dateRect, font: dateFont, color: accent, s: s, maxLines: 1) }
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
        skipCompassLine: Bool = false
    ) -> [MetaLine] {
        var result: [MetaLine] = []
        if config.showAddress && !data.address.isEmpty {
            result.append(MetaLine(text: "📍 \(data.address)", color: UIColor.white.withAlphaComponent(0.96)))
        }
        if config.showCoordinates {
            result.append(MetaLine(text: "🌐 \(data.coordinatesText)", color: UIColor.white.withAlphaComponent(0.86)))
        }
        if config.showWeather, let weather = data.weatherText, !weather.isEmpty {
            result.append(MetaLine(text: weather, color: UIColor.white.withAlphaComponent(0.92)))
        }
        if config.showCompass && !skipCompassLine, let compass = data.compassText {
            result.append(MetaLine(text: "🧭 La bàn: \(compass)", color: UIColor.white.withAlphaComponent(0.86)))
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

    private static func drawCompassDial(
        headingDegrees: Double,
        in rect: CGRect,
        accent: UIColor,
        s: CGFloat,
        cg: CGContext
    ) {
        let cx = rect.midX
        let cy = rect.midY
        let r = rect.width / 2

        cg.setFillColor(UIColor.black.withAlphaComponent(0.55).cgColor)
        cg.fillEllipse(in: rect)
        cg.setStrokeColor(accent.withAlphaComponent(0.85).cgColor)
        cg.setLineWidth(max(1.2, 1.8 * s))
        cg.strokeEllipse(in: rect.insetBy(dx: 1, dy: 1))

        // Vạch chia độ
        for i in 0..<12 {
            let angle = CGFloat(i) * (.pi / 6.0) - (.pi / 2.0)
            let isMajor = (i % 3 == 0)
            let rIn = r * (isMajor ? 0.72 : 0.80)
            let rOut = r * 0.90
            cg.setStrokeColor((isMajor ? UIColor.white : UIColor.white.withAlphaComponent(0.45)).cgColor)
            cg.setLineWidth(max(0.8, (isMajor ? 1.5 : 0.9) * s))
            cg.move(to: CGPoint(x: cx + cos(angle) * rIn, y: cy + sin(angle) * rIn))
            cg.addLine(to: CGPoint(x: cx + cos(angle) * rOut, y: cy + sin(angle) * rOut))
            cg.strokePath()
        }

        // Chữ B (Bắc) trên đỉnh vòng la bàn
        drawPlainText("B", in: CGRect(x: cx - 10 * s, y: rect.minY + 11 * s, width: 20 * s, height: 12 * s), font: UIFont.systemFont(ofSize: 9.5 * s, weight: .black), color: .systemRed, alignment: .center, maxLines: 1)

        // Kim chỉ hướng theo góc heading
        let rad = CGFloat(headingDegrees) * .pi / 180.0 - .pi / 2.0
        let tipX = cx + cos(rad) * (r * 0.62)
        let tipY = cy + sin(rad) * (r * 0.62)
        let tailX = cx - cos(rad) * (r * 0.32)
        let tailY = cy - sin(rad) * (r * 0.32)
        let perpX = -sin(rad) * (4.2 * s)
        let perpY = cos(rad) * (4.2 * s)

        // Nửa kim đỏ hướng đích
        cg.beginPath()
        cg.move(to: CGPoint(x: tipX, y: tipY))
        cg.addLine(to: CGPoint(x: cx + perpX, y: cy + perpY))
        cg.addLine(to: CGPoint(x: cx - perpX, y: cy - perpY))
        cg.closePath()
        cg.setFillColor(UIColor(red: 0.95, green: 0.24, blue: 0.24, alpha: 1.0).cgColor)
        cg.fillPath()

        // Nửa kim trắng đối diện
        cg.beginPath()
        cg.move(to: CGPoint(x: tailX, y: tailY))
        cg.addLine(to: CGPoint(x: cx + perpX, y: cy + perpY))
        cg.addLine(to: CGPoint(x: cx - perpX, y: cy - perpY))
        cg.closePath()
        cg.setFillColor(UIColor.white.withAlphaComponent(0.85).cgColor)
        cg.fillPath()

        // Chấm tâm
        let dotR = 3.2 * s
        cg.setFillColor(accent.cgColor)
        cg.fillEllipse(in: CGRect(x: cx - dotR, y: cy - dotR, width: dotR * 2, height: dotR * 2))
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
            let font = UIFont.systemFont(ofSize: 10 * s, weight: .semibold)
            drawPlainText("Bản đồ", in: rect.insetBy(dx: 4 * s, dy: max(2, rect.height / 2 - 7 * s)), font: font, color: UIColor.white.withAlphaComponent(0.7), alignment: .center, maxLines: 1)
        }
        cg.restoreGState()
        accent.withAlphaComponent(0.8).setStroke()
        path.lineWidth = max(1, 1.4 * s)
        path.stroke()
    }

    private static func drawStyledLogo(
        _ image: UIImage,
        in rect: CGRect,
        shape: LogoShape,
        cg: CGContext
    ) {
        cg.saveGState()
        switch shape {
        case .original:
            // Giữ nguyên tỷ lệ gốc & nền trong suốt PNG
            let aspect = image.size.width / max(1, image.size.height)
            let drawRect: CGRect
            if aspect >= 1 {
                let h = rect.width / aspect
                drawRect = CGRect(x: rect.minX, y: rect.midY - h / 2, width: rect.width, height: h)
            } else {
                let w = rect.height * aspect
                drawRect = CGRect(x: rect.midX - w / 2, y: rect.minY, width: w, height: rect.height)
            }
            image.draw(in: drawRect)
        case .rounded:
            let path = UIBezierPath(roundedRect: rect, cornerRadius: rect.width * 0.22)
            path.addClip()
            image.draw(in: rect)
        case .circle:
            let path = UIBezierPath(ovalIn: rect)
            path.addClip()
            image.draw(in: rect)
        }
        cg.restoreGState()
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
            with: CGSize(width: max(20, width), height: maxHeight),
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
