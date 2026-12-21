// Draws the SpaceNames app icon (1024×1024) to the path given as the first argument.
// Run: swift Icon/make-icon.swift Icon/icon-1024.png
import Cocoa

let size: CGFloat = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024, bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                           bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
func rgb(_ hex: Int, _ a: CGFloat = 1) -> NSColor {
  NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: a)
}
// Coordinates below are top-down (y from the top), converted on drawing.
func r(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> NSRect { NSRect(x: x, y: size - y - h, width: w, height: h) }

// Squircle on Apple's icon grid: 824 pt body, 100 pt margin all round.
let body = r(100, 100, 824, 824)
let squircle = NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185)
NSGraphicsContext.saveGraphicsState()
let shadow = NSShadow(); shadow.shadowColor = rgb(0, 0.35); shadow.shadowBlurRadius = 24; shadow.shadowOffset = NSSize(width: 0, height: -10)
shadow.set()
rgb(0x1B2A6B).setFill(); squircle.fill()
NSGraphicsContext.restoreGraphicsState()
NSGradient(colors: [rgb(0x2B4FD8), rgb(0x16205E)])!.draw(in: squircle, angle: -90)

squircle.addClip()

// Row of desktops like Mission Control's Spaces bar: one in front, its neighbours cut by the edge.
let tileW: CGFloat = 440, tileH: CGFloat = 275, gap: CGFloat = 18, labelH: CGFloat = 72
let groupH = tileH + gap + labelH
let tileX = (size - tileW) / 2
let tileY = (size - groupH) / 2
let sideW: CGFloat = 300, sideH: CGFloat = sideW * tileH / tileW, sideGap: CGFloat = 34
let sideY = tileY + (tileH - sideH) / 2

func desktop(_ rect: NSRect, radius: CGFloat, dim: Bool) {
  let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
  NSGraphicsContext.saveGraphicsState()
  path.addClip()
  NSGradient(colors: [rgb(0xFF9F5A), rgb(0xE8558E), rgb(0x7A4BD6)])!.draw(in: rect, angle: -60)
  if !dim {
    // Two windows; together they keep 44 pt to every edge of the desktop (440 × 275).
    rgb(0xFFFFFF, 0.70).setFill()
    NSBezierPath(roundedRect: NSRect(x: rect.minX + 236, y: rect.minY + 95, width: 160, height: 136), xRadius: 14, yRadius: 14).fill()
    rgb(0xFFFFFF, 0.94).setFill()
    NSBezierPath(roundedRect: NSRect(x: rect.minX + 44, y: rect.minY + 44, width: 210, height: 160), xRadius: 14, yRadius: 14).fill()
  }
  if dim { rgb(0x0B1240, 0.45).setFill(); rect.fill() }
  NSGraphicsContext.restoreGraphicsState()
}
desktop(r(tileX - sideGap - sideW, sideY, sideW, sideH), radius: 22, dim: true)
desktop(r(tileX + tileW + sideGap, sideY, sideW, sideH), radius: 22, dim: true)

let front = r(tileX, tileY, tileW, tileH)
desktop(front, radius: 28, dim: false)

// The name label: black, exactly as wide as the desktop above it, with a "name" bar centred in it.
let label = r(tileX, tileY + tileH + gap, tileW, labelH)
rgb(0x000000).setFill()
NSBezierPath(roundedRect: label, xRadius: 20, yRadius: 20).fill()
let barW: CGFloat = 220, barH: CGFloat = 20
rgb(0xFFFFFF).setFill()
NSBezierPath(roundedRect: NSRect(x: label.midX - barW / 2, y: label.midY - barH / 2, width: barW, height: barH), xRadius: 10, yRadius: 10).fill()

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
