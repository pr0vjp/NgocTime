import UIKit
import CoreImage

/// Áp dụng 8 bộ lọc màu CoreImage lên ảnh chụp & ảnh Import với hiệu năng cao.
enum ImageFilterService {
    private static let sharedContext = CIContext(options: [.useSoftwareRenderer: false])

    static func apply(_ filter: CameraFilter, to image: UIImage) -> UIImage {
        if filter == .original {
            return image
        }
        guard let cgInput = image.cgImage else {
            return image
        }
        var ciImage = CIImage(cgImage: cgInput)

        switch filter {
        case .original:
            return image

        case .vivid:
            if let f = CIFilter(name: "CIColorControls") {
                f.setValue(ciImage, forKey: kCIInputImageKey)
                f.setValue(1.32, forKey: kCIInputSaturationKey)
                f.setValue(1.12, forKey: kCIInputContrastKey)
                f.setValue(0.03, forKey: kCIInputBrightnessKey)
                if let out = f.outputImage { ciImage = out }
            }

        case .warm:
            if let f = CIFilter(name: "CITemperatureAndTint") {
                f.setValue(ciImage, forKey: kCIInputImageKey)
                f.setValue(CIVector(x: 6500, y: 0), forKey: "inputNeutral")
                f.setValue(CIVector(x: 5200, y: 8), forKey: "inputTargetNeutral")
                if let out = f.outputImage { ciImage = out }
            }
            if let c = CIFilter(name: "CIColorControls") {
                c.setValue(ciImage, forKey: kCIInputImageKey)
                c.setValue(1.10, forKey: kCIInputSaturationKey)
                c.setValue(1.04, forKey: kCIInputContrastKey)
                if let out = c.outputImage { ciImage = out }
            }

        case .cool:
            if let f = CIFilter(name: "CITemperatureAndTint") {
                f.setValue(ciImage, forKey: kCIInputImageKey)
                f.setValue(CIVector(x: 6500, y: 0), forKey: "inputNeutral")
                f.setValue(CIVector(x: 7800, y: -4), forKey: "inputTargetNeutral")
                if let out = f.outputImage { ciImage = out }
            }

        case .document:
            // Rõ nét công trường: tăng tương phản, giảm màu nhẹ, tăng độ nét chữ & chi tiết
            if let c = CIFilter(name: "CIColorControls") {
                c.setValue(ciImage, forKey: kCIInputImageKey)
                c.setValue(0.90, forKey: kCIInputSaturationKey)
                c.setValue(1.24, forKey: kCIInputContrastKey)
                c.setValue(0.04, forKey: kCIInputBrightnessKey)
                if let out = c.outputImage { ciImage = out }
            }
            if let s = CIFilter(name: "CISharpenLuminance") {
                s.setValue(ciImage, forKey: kCIInputImageKey)
                s.setValue(0.65, forKey: kCIInputSharpnessKey)
                if let out = s.outputImage { ciImage = out }
            }

        case .bright:
            if let c = CIFilter(name: "CIColorControls") {
                c.setValue(ciImage, forKey: kCIInputImageKey)
                c.setValue(1.12, forKey: kCIInputSaturationKey)
                c.setValue(1.06, forKey: kCIInputContrastKey)
                c.setValue(0.08, forKey: kCIInputBrightnessKey)
                if let out = c.outputImage { ciImage = out }
            }

        case .film:
            if let f = CIFilter(name: "CIPhotoEffectFade") {
                f.setValue(ciImage, forKey: kCIInputImageKey)
                if let out = f.outputImage { ciImage = out }
            }
            if let c = CIFilter(name: "CIColorControls") {
                c.setValue(ciImage, forKey: kCIInputImageKey)
                c.setValue(1.06, forKey: kCIInputContrastKey)
                if let out = c.outputImage { ciImage = out }
            }

        case .bw:
            if let f = CIFilter(name: "CIPhotoEffectNoir") {
                f.setValue(ciImage, forKey: kCIInputImageKey)
                if let out = f.outputImage { ciImage = out }
            }
        }

        let extent = CGRect(origin: .zero, size: CGSize(width: cgInput.width, height: cgInput.height))
        guard let outputCG = sharedContext.createCGImage(ciImage, from: extent) else {
            return image
        }
        return UIImage(cgImage: outputCG, scale: image.scale, orientation: image.imageOrientation)
    }
}
