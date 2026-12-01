import Foundation
import AppKit

let inputPath = "/Users/trackingmaps/.gemini/antigravity/brain/03a124c7-0fad-4e53-9348-1ccc64d714f9/.user_uploaded/media_1793883432217_0092ef8b.jpg"
guard let image = NSImage(contentsOfFile: inputPath),
      let rep = image.representations.first as? NSBitmapImageRep else {
    print("Error loading image")
    exit(1)
}

func savePNG(rep: NSBitmapImageRep, path: String) {
    if let data = rep.representation(using: .png, properties: [:]) {
        try? data.write(to: URL(fileURLWithPath: path))
        print("Saved: \(path) (\(rep.pixelsWide)x\(rep.pixelsHigh))")
    }
}

// ─── 1. EXTRACT APP ICON SQUIRCLE ─────────────────────────────────────────────
// Squircle is centered at X: [56, 500], Y: [100, 544] (444x444)
let iconCropRect = CGRect(x: 56, y: 100, width: 444, height: 444)
let iconImage = NSImage(size: iconCropRect.size)
iconImage.lockFocus()
let fromRect = NSRect(x: 56, y: CGFloat(rep.pixelsHigh) - 544, width: 444, height: 444)
image.draw(in: NSRect(origin: .zero, size: iconCropRect.size), from: fromRect, operation: .copy, fraction: 1.0)
iconImage.unlockFocus()

if let tiff = iconImage.tiffRepresentation, let iconRep = NSBitmapImageRep(data: tiff) {
    savePNG(rep: iconRep, path: "assets/images/jcop360_app_icon.png")
    
    // Also update iOS AppIcon 1024x1024
    let target1024 = NSImage(size: NSSize(width: 1024, height: 1024))
    target1024.lockFocus()
    NSGraphicsContext.current?.imageInterpolation = .high
    iconImage.draw(in: NSRect(x: 0, y: 0, width: 1024, height: 1024))
    target1024.unlockFocus()
    if let tiff1024 = target1024.tiffRepresentation, let rep1024 = NSBitmapImageRep(data: tiff1024) {
        savePNG(rep: rep1024, path: "ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png")
    }
}

// ─── 2. EXTRACT RIGHT LOGO WITH TRANSPARENCY ─────────────────────────────────
// Logo bounds: X: [545, 985], Y: [128, 510]
let logoWidth = 985 - 545
let logoHeight = 510 - 128
let logoRep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: logoWidth,
    pixelsHigh: logoHeight,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: logoWidth * 4,
    bitsPerPixel: 32
)!

for dy in 0..<logoHeight {
    for dx in 0..<logoWidth {
        let sx = 545 + dx
        let sy = 128 + dy
        if let c = rep.colorAt(x: sx, y: sy) {
            let r = c.redComponent
            let g = c.greenComponent
            let b = c.blueComponent
            
            // White or near white background removal
            // If near white, calculate alpha smoothly
            let brightness = (r + g + b) / 3.0
            if brightness > 0.94 {
                logoRep.setColor(NSColor(red: r, green: g, blue: b, alpha: 0.0), atX: dx, y: dy)
            } else if brightness > 0.88 {
                let alpha = (0.94 - brightness) / 0.06
                logoRep.setColor(NSColor(red: r, green: g, blue: b, alpha: alpha), atX: dx, y: dy)
            } else {
                logoRep.setColor(NSColor(red: r, green: g, blue: b, alpha: 1.0), atX: dx, y: dy)
            }
        }
    }
}
savePNG(rep: logoRep, path: "assets/images/jcop360_logo_transparent.png")

// ─── 3. EXTRACT EMBLEM ALONE (FIGURES + SWOOSH) ──────────────────────────────
// Y: [128, 320]
let emblemHeight = 320 - 128
let emblemRep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: logoWidth,
    pixelsHigh: emblemHeight,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: logoWidth * 4,
    bitsPerPixel: 32
)!

for dy in 0..<emblemHeight {
    for dx in 0..<logoWidth {
        let sx = 545 + dx
        let sy = 128 + dy
        if let c = rep.colorAt(x: sx, y: sy) {
            let r = c.redComponent
            let g = c.greenComponent
            let b = c.blueComponent
            let brightness = (r + g + b) / 3.0
            if brightness > 0.94 {
                emblemRep.setColor(NSColor(red: r, green: g, blue: b, alpha: 0.0), atX: dx, y: dy)
            } else if brightness > 0.88 {
                let alpha = (0.94 - brightness) / 0.06
                emblemRep.setColor(NSColor(red: r, green: g, blue: b, alpha: alpha), atX: dx, y: dy)
            } else {
                emblemRep.setColor(NSColor(red: r, green: g, blue: b, alpha: 1.0), atX: dx, y: dy)
            }
        }
    }
}
savePNG(rep: emblemRep, path: "assets/images/jcop360_emblem.png")

print("All logo assets extracted successfully!")
