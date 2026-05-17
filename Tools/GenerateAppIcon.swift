import CoreGraphics
import ImageIO
import Foundation
import UniformTypeIdentifiers

struct IconImage {
    let filename: String
    let size: Int
}

let scriptURL = URL(fileURLWithPath: #filePath)
let projectRoot = scriptURL.deletingLastPathComponent().deletingLastPathComponent()
let sourceURL = projectRoot.appendingPathComponent("iCloudMusic.png")
let appIconDirectory = projectRoot.appendingPathComponent("Sources/iCloudMusicPlayer/Resources/Assets.xcassets/AppIcon.appiconset")
let brandMarkDirectory = projectRoot.appendingPathComponent("Sources/iCloudMusicPlayer/Resources/Assets.xcassets/BrandMark.imageset")

guard
    let source = CGImageSourceCreateWithURL(sourceURL as CFURL, nil),
    let sourceImage = CGImageSourceCreateImageAtIndex(source, 0, [
        kCGImageSourceShouldCache: true
    ] as CFDictionary)
else {
    fatalError("Unable to load source icon at \(sourceURL.path)")
}

try FileManager.default.createDirectory(at: appIconDirectory, withIntermediateDirectories: true)
try FileManager.default.createDirectory(at: brandMarkDirectory, withIntermediateDirectories: true)

let appIcons: [IconImage] = [
    IconImage(filename: "AppIcon-20@2x.png", size: 40),
    IconImage(filename: "AppIcon-20@3x.png", size: 60),
    IconImage(filename: "AppIcon-29@2x.png", size: 58),
    IconImage(filename: "AppIcon-29@3x.png", size: 87),
    IconImage(filename: "AppIcon-40@2x.png", size: 80),
    IconImage(filename: "AppIcon-40@3x.png", size: 120),
    IconImage(filename: "AppIcon-60@2x.png", size: 120),
    IconImage(filename: "AppIcon-60@3x.png", size: 180),
    IconImage(filename: "AppIcon-20-ipad@1x.png", size: 20),
    IconImage(filename: "AppIcon-20-ipad@2x.png", size: 40),
    IconImage(filename: "AppIcon-29-ipad@1x.png", size: 29),
    IconImage(filename: "AppIcon-29-ipad@2x.png", size: 58),
    IconImage(filename: "AppIcon-40-ipad@1x.png", size: 40),
    IconImage(filename: "AppIcon-40-ipad@2x.png", size: 80),
    IconImage(filename: "AppIcon-76@1x.png", size: 76),
    IconImage(filename: "AppIcon-76@2x.png", size: 152),
    IconImage(filename: "AppIcon-83.5@2x.png", size: 167),
    IconImage(filename: "AppIcon-1024.png", size: 1024),
    IconImage(filename: "AppIcon-mac-16.png", size: 16),
    IconImage(filename: "AppIcon-mac-32.png", size: 32),
    IconImage(filename: "AppIcon-mac-64.png", size: 64),
    IconImage(filename: "AppIcon-mac-128.png", size: 128),
    IconImage(filename: "AppIcon-mac-256.png", size: 256),
    IconImage(filename: "AppIcon-mac-512.png", size: 512),
    IconImage(filename: "AppIcon-mac-1024.png", size: 1024)
]

let brandMarks: [IconImage] = [
    IconImage(filename: "BrandMark.png", size: 64),
    IconImage(filename: "BrandMark@2x.png", size: 128),
    IconImage(filename: "BrandMark@3x.png", size: 192)
]

for icon in appIcons {
    let data = resizedPNG(from: sourceImage, size: icon.size)
    try data.write(to: appIconDirectory.appendingPathComponent(icon.filename))
}

for mark in brandMarks {
    let data = resizedPNG(from: sourceImage, size: mark.size)
    try data.write(to: brandMarkDirectory.appendingPathComponent(mark.filename))
}

func resizedPNG(from image: CGImage, size: Int) -> Data {
    let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    let bitmapInfo = CGImageAlphaInfo.noneSkipLast.rawValue | CGImageByteOrderInfo.order32Big.rawValue

    guard let context = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: size * 4,
        space: colorSpace,
        bitmapInfo: bitmapInfo
    ) else {
        fatalError("Unable to create \(size)x\(size) bitmap context")
    }

    let canvas = CGRect(x: 0, y: 0, width: size, height: size)
    context.interpolationQuality = .high
    context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    context.fill(canvas)

    let sourceSize = CGSize(width: image.width, height: image.height)
    let scale = max(canvas.width / sourceSize.width, canvas.height / sourceSize.height)
    let drawSize = CGSize(width: sourceSize.width * scale, height: sourceSize.height * scale)
    let drawRect = CGRect(
        x: (canvas.width - drawSize.width) / 2,
        y: (canvas.height - drawSize.height) / 2,
        width: drawSize.width,
        height: drawSize.height
    )

    context.draw(image, in: drawRect)

    guard let resizedImage = context.makeImage() else {
        fatalError("Unable to create \(size)x\(size) resized image")
    }

    let data = NSMutableData()
    guard
        let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
    else {
        fatalError("Unable to create PNG destination")
    }

    CGImageDestinationAddImage(destination, resizedImage, [
        kCGImageDestinationLossyCompressionQuality: 1.0
    ] as CFDictionary)

    guard CGImageDestinationFinalize(destination) else {
        fatalError("Unable to encode \(size)x\(size) PNG")
    }

    return data as Data
}
