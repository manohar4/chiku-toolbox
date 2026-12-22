import Foundation
import AppKit
import Vision
import CoreImage
import ImageIO
import UniformTypeIdentifiers

enum ImageTools {
    static func loadCGImage(_ url: URL) throws -> CGImage {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            throw ToolError.message("Could not open that image.")
        }
        // Thumbnail API with transform applies EXIF orientation, so portrait
        // phone photos don't come out sideways.
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 20000
        ]
        guard let img = CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary) else {
            throw ToolError.message("Could not open that image.")
        }
        return img
    }
    static func save(_ image: CGImage, name: String, ext: String = "png") throws -> URL {
        let out = try Output.folder().appendingPathComponent(name + "." + ext)
        let type: UTType = ext == "jpg" ? .jpeg : .png
        guard let dest = CGImageDestinationCreateWithURL(out as CFURL, type.identifier as CFString, 1, nil) else {
            throw ToolError.message("Could not create output image.")
        }
        let props: [CFString: Any] = ext == "jpg" ? [kCGImageDestinationLossyCompressionQuality: 0.9] : [:]
        CGImageDestinationAddImage(dest, image, props as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { throw ToolError.message("Image writing failed.") }
        return out
    }
    static func baseName(_ url: URL, _ suffix: String) -> String {
        url.deletingPathExtension().lastPathComponent + suffix
    }

    // Vision foreground-instance mask (macOS 14+)
    static func removeBackground(_ input: URL) throws -> URL {
        let image = try loadCGImage(input)
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        try handler.perform([request])
        guard let observation = request.results?.first else {
            throw ToolError.message("No subject found in this photo.")
        }
        let buffer = try observation.generateMaskedImage(
            ofInstances: observation.allInstances, from: handler, croppedToInstancesExtent: false)
        let ci = CIImage(cvPixelBuffer: buffer)
        guard let masked = CIContext().createCGImage(ci, from: ci.extent) else {
            throw ToolError.message("Could not render background-removed image.")
        }
        return try save(masked, name: baseName(input, "-no-bg"))
    }

    static func resize(_ input: URL, width: Int, ext: String) throws -> URL {
        let image = try loadCGImage(input)
        let scale = CGFloat(width) / CGFloat(image.width)
        let height = max(1, Int(CGFloat(image.height) * scale))
        guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw ToolError.message("Could not create canvas.")
        }
        ctx.interpolationQuality = .high
        if ext == "jpg" { // JPEG has no transparency: paint white first
            ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let out = ctx.makeImage() else { throw ToolError.message("Resize failed.") }
        return try save(out, name: baseName(input, "-\(width)px"), ext: ext)
    }

    static func blurFaces(_ input: URL) throws -> URL {
        let image = try loadCGImage(input)
        let request = VNDetectFaceRectanglesRequest()
        try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        let faces = request.results ?? []
        guard !faces.isEmpty else { throw ToolError.message("No faces found in this photo.") }
        // Pixelated copy of whole image, then paste face regions over original.
        let ci = CIImage(cgImage: image)
        let pix = CIFilter(name: "CIPixellate")!
        pix.setValue(ci, forKey: kCIInputImageKey)
        pix.setValue(max(12, CGFloat(image.width) / 60), forKey: kCIInputScaleKey)
        let ciCtx = CIContext()
        guard let pixOut = pix.outputImage,
              let pixCG = ciCtx.createCGImage(pixOut, from: ci.extent) else {
            throw ToolError.message("Pixelation failed.")
        }
        guard let ctx = CGContext(data: nil, width: image.width, height: image.height,
                                  bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw ToolError.message("Could not create canvas.")
        }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        for face in faces {
            let b = face.boundingBox
            let rect = CGRect(x: b.minX * CGFloat(image.width), y: b.minY * CGFloat(image.height),
                              width: b.width * CGFloat(image.width), height: b.height * CGFloat(image.height))
            if let crop = pixCG.cropping(to: CGRect(x: rect.minX, y: CGFloat(image.height) - rect.maxY,
                                                     width: rect.width, height: rect.height)) {
                ctx.draw(crop, in: rect)
            }
        }
        guard let out = ctx.makeImage() else { throw ToolError.message("Blur failed.") }
        return try save(out, name: baseName(input, "-faces-blurred"))
    }

    /// Re-encode from raw pixels: EXIF/GPS/camera data simply isn't carried over.
    static func removeMetadata(_ input: URL) throws -> URL {
        let image = try loadCGImage(input)
        return try save(image, name: baseName(input, "-clean"), ext: "png")
    }

    static func beautify(_ input: URL, padding: CGFloat = 80, corner: CGFloat = 24) throws -> URL {
        let image = try loadCGImage(input)
        let w = image.width + Int(padding * 2), h = image.height + Int(padding * 2)
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw ToolError.message("Could not create canvas.")
        }
        let colors = [NSColor.systemIndigo.cgColor, NSColor.systemPurple.cgColor] as CFArray
        if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
            ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: h), end: CGPoint(x: w, y: 0), options: [])
        }
        let rect = CGRect(x: padding, y: padding, width: CGFloat(image.width), height: CGFloat(image.height))
        let path = CGPath(roundedRect: rect, cornerWidth: corner, cornerHeight: corner, transform: nil)
        // Shadow first (unclipped, or it would be cut off), then the image.
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 32,
                      color: NSColor.black.withAlphaComponent(0.35).cgColor)
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.addPath(path); ctx.fillPath()
        ctx.restoreGState()
        ctx.saveGState()
        ctx.addPath(path); ctx.clip()
        ctx.draw(image, in: rect)
        ctx.restoreGState()
        guard let out = ctx.makeImage() else { throw ToolError.message("Beautify failed.") }
        return try save(out, name: baseName(input, "-beautified"))
    }

    // QR
    static func makeQR(text: String) throws -> URL {
        guard let filter = CIFilter(name: "CIQRCodeGenerator") else { throw ToolError.message("QR unavailable.") }
        filter.setValue(Data(text.utf8), forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let output = filter.outputImage else { throw ToolError.message("QR generation failed.") }
        guard let small = CIContext().createCGImage(output, from: output.extent) else {
            throw ToolError.message("QR rendering failed.")
        }
        let side = small.width * 12
        guard let ctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw ToolError.message("QR rendering failed.")
        }
        ctx.interpolationQuality = .none // keep modules sharp, not blurry
        ctx.draw(small, in: CGRect(x: 0, y: 0, width: side, height: side))
        guard let cg = ctx.makeImage() else { throw ToolError.message("QR rendering failed.") }
        return try save(cg, name: "qr-code")
    }
    static func readQR(_ input: URL) throws -> String {
        let image = try loadCGImage(input)
        let detector = CIDetector(ofType: CIDetectorTypeQRCode, context: nil,
                                  options: [CIDetectorAccuracy: CIDetectorAccuracyHigh])
        let features = detector?.features(in: CIImage(cgImage: image)) as? [CIQRCodeFeature] ?? []
        let values = features.compactMap { $0.messageString }
        guard !values.isEmpty else { throw ToolError.message("No QR code found in that image.") }
        return values.joined(separator: "\n")
    }
}
