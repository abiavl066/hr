import AppKit
import CoreGraphics
import Foundation

let width = 3840
let height = 1646

let colorSpace = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(
    data: nil,
    width: width,
    height: height,
    bitsPerComponent: 8,
    bytesPerRow: width * 4,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
) else {
    fatalError("Failed to create CGContext")
}

// Background gradient (#07152B -> #0C2340 -> #12345B)
let gradientColors = [
    CGColor(red: 7/255, green: 21/255, blue: 43/255, alpha: 1.0),
    CGColor(red: 12/255, green: 35/255, blue: 64/255, alpha: 1.0),
    CGColor(red: 18/255, green: 52/255, blue: 91/255, alpha: 1.0)
] as CFArray

if let gradient = CGGradient(colorsSpace: colorSpace, colors: gradientColors, locations: [0.0, 0.5, 1.0]) {
    ctx.drawLinearGradient(
        gradient,
        start: CGPoint(x: 0, y: 0),
        end: CGPoint(x: width, y: height),
        options: []
    )
}

// Subtle gold accent glow on top-right
if let glow = CGGradient(
    colorsSpace: colorSpace,
    colors: [
        CGColor(red: 212/255, green: 175/255, blue: 55/255, alpha: 0.18),
        CGColor(red: 212/255, green: 175/255, blue: 55/255, alpha: 0.0)
    ] as CFArray,
    locations: [0.0, 1.0]
) {
    ctx.drawRadialGradient(
        glow,
        startCenter: CGPoint(x: 2950, y: 1200),
        startRadius: 20,
        endCenter: CGPoint(x: 2950, y: 1200),
        endRadius: 900,
        options: []
    )
}

// Draw Jcop360 logo on the left
let logoPath = "assets/images/jcop360_logo_transparent.png"
if let logoImage = NSImage(contentsOfFile: logoPath),
   let cgLogo = logoImage.cgImage(forProposedRect: nil, context: nil, hints: nil) {
    let targetH: CGFloat = 680
    let aspect = CGFloat(cgLogo.width) / CGFloat(cgLogo.height)
    let targetW = targetH * aspect
    let rect = CGRect(
        x: 520,
        y: (CGFloat(height) - targetH) / 2.0,
        width: targetW,
        height: targetH
    )
    ctx.draw(cgLogo, in: rect)
}

// Draw Title & Subtitle using NSGraphicsContext
let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = nsCtx

let titleAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 190, weight: .heavy),
    .foregroundColor: NSColor.white
]
let title = NSAttributedString(string: "Jcop360", attributes: titleAttrs)
title.draw(at: NSPoint(x: 1380, y: 830))

let subtitleAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 78, weight: .medium),
    .foregroundColor: NSColor(red: 212/255, green: 175/255, blue: 55/255, alpha: 1.0)
]
let subtitle = NSAttributedString(string: "Smart HR, Attendance & Leave Management", attributes: subtitleAttrs)
subtitle.draw(at: NSPoint(x: 1385, y: 700))

NSGraphicsContext.restoreGraphicsState()

guard let outputImage = ctx.makeImage() else {
    fatalError("Failed to make CGImage")
}

let rep = NSBitmapImageRep(cgImage: outputImage)
guard let pngData = rep.representation(using: .png, properties: [:]) else {
    fatalError("Failed to encode PNG")
}

let outDir = "appstore_assets"
try FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
let outPath = "\(outDir)/jcop360_header_3840x1646.png"
try pngData.write(to: URL(fileURLWithPath: outPath))
print("Generated \(outPath) (\(width)x\(height))")
