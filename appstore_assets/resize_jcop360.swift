import AppKit
import CoreGraphics
import Foundation

let sourceDir = FileManager.default.homeDirectoryForCurrentUser
    .appendingPathComponent("Documents/JCOP360")
let outBase = sourceDir.appendingPathComponent("appstore_ready")
let screenshotsDir = outBase.appendingPathComponent("screenshots_1206x2622")
let ipad13Dir = outBase.appendingPathComponent("ipad_13inch_2064x2752")
let headersDir = outBase.appendingPathComponent("header_3840x1646")
let searchResultsDir = outBase.appendingPathComponent("search_results_1920x1280")

let fm = FileManager.default
try fm.createDirectory(at: screenshotsDir, withIntermediateDirectories: true)
try fm.createDirectory(at: ipad13Dir, withIntermediateDirectories: true)
try fm.createDirectory(at: headersDir, withIntermediateDirectories: true)
try fm.createDirectory(at: searchResultsDir, withIntermediateDirectories: true)

func renderAspectFit(image: NSImage, width: Int, height: Int, outURL: URL) throws {
    guard let cgSrc = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
        return
    }
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    ) else { return }

    // Fill background (#0C2340)
    ctx.setFillColor(CGColor(red: 12/255, green: 35/255, blue: 64/255, alpha: 1.0))
    ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))

    let srcW = CGFloat(cgSrc.width)
    let srcH = CGFloat(cgSrc.height)
    let dstW = CGFloat(width)
    let dstH = CGFloat(height)

    let scale = min(dstW / srcW, dstH / srcH)
    let drawW = srcW * scale
    let drawH = srcH * scale
    let drawX = (dstW - drawW) / 2.0
    let drawY = (dstH - drawH) / 2.0

    ctx.interpolationQuality = .high
    ctx.draw(cgSrc, in: CGRect(x: drawX, y: drawY, width: drawW, height: drawH))

    guard let outCG = ctx.makeImage() else { return }
    let rep = NSBitmapImageRep(cgImage: outCG)
    if let data = rep.representation(using: .png, properties: [:]) {
        try data.write(to: outURL)
    }
}

let files = try fm.contentsOfDirectory(at: sourceDir, includingPropertiesForKeys: nil)
let imageExts = Set(["png", "jpg", "jpeg", "webp"])

var count = 0
for url in files {
    let ext = url.pathExtension.lowercased()
    guard imageExts.contains(ext), let img = NSImage(contentsOf: url) else { continue }
    let baseName = url.deletingPathExtension().lastPathComponent + ".png"

    try renderAspectFit(
        image: img,
        width: 1206,
        height: 2622,
        outURL: screenshotsDir.appendingPathComponent(baseName)
    )
    try renderAspectFit(
        image: img,
        width: 2064,
        height: 2752,
        outURL: ipad13Dir.appendingPathComponent(baseName)
    )
    try renderAspectFit(
        image: img,
        width: 3840,
        height: 1646,
        outURL: headersDir.appendingPathComponent(baseName)
    )
    try renderAspectFit(
        image: img,
        width: 1920,
        height: 1280,
        outURL: searchResultsDir.appendingPathComponent(baseName)
    )
    count += 1
    print("Processed: \(url.lastPathComponent)")
}

print("Done! Processed \(count) image(s) into \(outBase.path)")
