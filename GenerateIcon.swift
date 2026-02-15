import Cocoa
import CoreGraphics

// Configuration
let size = CGSize(width: 1024, height: 1024)
let outputURL = URL(fileURLWithPath: "AppIcon.png")

// Create Image
let image = NSImage(size: size)
image.lockFocus()

// Context
guard let context = NSGraphicsContext.current?.cgContext else {
    print("Failed to get graphics context")
    exit(1)
}

// Background (White rounded square for macOS standard)
// macOS icons usually have a specific shape (rounded rect), but the system applies the mask if we provide a square.
// However, "Squircle" is the standard. Let's draw a full canvas white background or transparent?
// macOS icons should be full bleed if they are "App Icons" in the modern style (Big Sur+), they are usually contained in a rounded rect.
// Let's draw the standard white rounded rect background.

let rectPath = CGPath(roundedRect: CGRect(origin: .zero, size: size), cornerWidth: 220, cornerHeight: 220, transform: nil)
context.addPath(rectPath)
context.clip()

// Fill Background
context.setFillColor(NSColor.white.cgColor)
context.fill(CGRect(origin: .zero, size: size))

// Draw Geometric Shapes (Abstract Translation)
// Two overlapping chat bubbles: Blue and Pink

let center = CGPoint(x: size.width / 2, y: size.height / 2)
let bubbleSize = CGSize(width: 500, height: 400)
let offset: CGFloat = 80

// Bubble 1 (Blue - English) - Top Left
let bubble1Rect = CGRect(x: center.x - bubbleSize.width/2 - offset, y: center.y - bubbleSize.height/2 + offset, width: bubbleSize.width, height: bubbleSize.height)
let bubble1Path = CGPath(roundedRect: bubble1Rect, cornerWidth: 100, cornerHeight: 100, transform: nil)

context.setFillColor(NSColor(red: 0.0, green: 0.6, blue: 1.0, alpha: 0.9).cgColor) // Vibrant Blue
context.addPath(bubble1Path)
context.fillPath()

// Bubble 2 (Magenta - Portuguese) - Bottom Right
let bubble2Rect = CGRect(x: center.x - bubbleSize.width/2 + offset, y: center.y - bubbleSize.height/2 - offset, width: bubbleSize.width, height: bubbleSize.height)
let bubble2Path = CGPath(roundedRect: bubble2Rect, cornerWidth: 100, cornerHeight: 100, transform: nil)

// Use blending mode for intersection
context.setBlendMode(.multiply)
context.setFillColor(NSColor(red: 1.0, green: 0.0, blue: 0.6, alpha: 0.9).cgColor) // Vibrant Magenta
context.addPath(bubble2Path)
context.fillPath()

// Reset Blend Mode
context.setBlendMode(.normal)

// Add "Text" lines inside bubbles to signify translation
context.setStrokeColor(NSColor.white.withAlphaComponent(0.8).cgColor)
context.setLineWidth(40)
context.setLineCap(.round)

// Lines in Blue Bubble
let b1Center = CGPoint(x: bubble1Rect.midX, y: bubble1Rect.midY)
context.move(to: CGPoint(x: b1Center.x - 100, y: b1Center.y + 40))
context.addLine(to: CGPoint(x: b1Center.x + 100, y: b1Center.y + 40))
context.strokePath()

context.move(to: CGPoint(x: b1Center.x - 100, y: b1Center.y - 40))
context.addLine(to: CGPoint(x: b1Center.x + 50, y: b1Center.y - 40))
context.strokePath()

// Lines in Magenta Bubble
let b2Center = CGPoint(x: bubble2Rect.midX, y: bubble2Rect.midY)
context.move(to: CGPoint(x: b2Center.x - 100, y: b2Center.y + 40))
context.addLine(to: CGPoint(x: b2Center.x + 100, y: b2Center.y + 40))
context.strokePath()

context.move(to: CGPoint(x: b2Center.x - 100, y: b2Center.y - 40))
context.addLine(to: CGPoint(x: b2Center.x + 50, y: b2Center.y - 40))
context.strokePath()


image.unlockFocus()

// Save to Disk
if let tiffData = image.tiffRepresentation,
   let bitmap = NSBitmapImageRep(data: tiffData),
   let pngData = bitmap.representation(using: .png, properties: [:]) {
    try? pngData.write(to: outputURL)
    print("Icon generated at \(outputURL.path)")
} else {
    print("Failed to save image")
}
