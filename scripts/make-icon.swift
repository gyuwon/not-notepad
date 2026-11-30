#!/usr/bin/env swift
// Draws the Not Notepad app icon with CoreGraphics and builds AppIcon.icns.
//
// Usage:
//   swift scripts/make-icon.swift <output-dir> [--keep-iconset] [--preview <preview-dir>]
//
// Writes <output-dir>/AppIcon.iconset/*.png, packs it into
// <output-dir>/AppIcon.icns with iconutil, then deletes the iconset unless
// --keep-iconset is given. To refresh the bundled icon:
//   swift scripts/make-icon.swift Resources
//
// The artwork is full-bleed: an opaque square with no margin, shadow or
// rounded corners. macOS 26 applies its own squircle mask; artwork with a
// transparent margin gets shrunk into a gray container instead. Important
// content stays inside the central ~824 px safe area.
//
// With --preview, also writes icon-1024.png, a masked 1024 preview and size
// sheets on light and dark backgrounds to <preview-dir>. Output is
// deterministic: no text, fonts, randomness or timestamps are involved.

import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// MARK: - Palette

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    let r = CGFloat((hex >> 16) & 0xFF) / 255
    let g = CGFloat((hex >> 8) & 0xFF) / 255
    let b = CGFloat(hex & 0xFF) / 255
    return CGColor(srgbRed: r, green: g, blue: b, alpha: alpha)
}

let bgTop = rgb(0x6FC6F6)      // sky blue
let bgBottom = rgb(0x4AAEEC)   // slightly deeper sky blue
let paper = rgb(0xFFFFFF)
let ruleColor = rgb(0x5DB3EA)  // sky-blue rules on the sheet
let ruleSmall = rgb(0x3E9BE0)  // stronger rules for 16/32 px
let ringColor = rgb(0x1E5C96)  // navy binding rings

// MARK: - Geometry (1024 x 1024 design space, origin bottom-left)

let canvas: CGFloat = 1024

/// Continuous-corner rounded rectangle approximated with superellipse
/// corners. Only used to preview the system mask; never baked into the icon.
func squirclePath(_ rect: CGRect, radius r: CGFloat) -> CGPath {
    let path = CGMutablePath()
    let n: CGFloat = 5
    let steps = 64
    let corners: [(CGPoint, CGFloat)] = [
        (CGPoint(x: rect.maxX - r, y: rect.minY + r), -.pi / 2),
        (CGPoint(x: rect.maxX - r, y: rect.maxY - r), 0),
        (CGPoint(x: rect.minX + r, y: rect.maxY - r), .pi / 2),
        (CGPoint(x: rect.minX + r, y: rect.minY + r), .pi),
    ]
    var first = true
    for (c, start) in corners {
        for i in 0...steps {
            let t = start + (CGFloat(i) / CGFloat(steps)) * (.pi / 2)
            let x = c.x + r * copysign(pow(abs(cos(t)), 2 / n), cos(t))
            let y = c.y + r * copysign(pow(abs(sin(t)), 2 / n), sin(t))
            if first { path.move(to: CGPoint(x: x, y: y)); first = false } else { path.addLine(to: CGPoint(x: x, y: y)) }
        }
    }
    path.closeSubpath()
    return path
}

func linearGradient(_ ctx: CGContext, _ colors: [CGColor], from: CGPoint, to: CGPoint) {
    let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: colors as CFArray, locations: nil)!
    ctx.drawLinearGradient(g, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
}

func fillRounded(_ ctx: CGContext, _ rect: CGRect, _ r: CGFloat, _ color: CGColor) {
    ctx.setFillColor(color)
    ctx.addPath(CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil))
    ctx.fillPath()
}

// MARK: - Drawing

/// Draws the icon into `ctx`, already scaled to the 1024 design space.
/// `pixels` is the real output size; 16 and 32 px get pixel-grid layouts.
///
/// Flat design: sky-blue field, a white sheet, navy rings through its left
/// edge and a few sky-blue rules.
func drawIcon(_ ctx: CGContext, pixels: Int) {
    let u = canvas / CGFloat(pixels)  // one output pixel in design units

    // Full-bleed background with a barely-there vertical gradient.
    linearGradient(ctx, [bgTop, bgBottom], from: CGPoint(x: 0, y: canvas), to: CGPoint(x: 0, y: 0))

    if pixels <= 16 {
        ctx.setFillColor(paper)
        ctx.fill(CGRect(x: 4 * u, y: 2 * u, width: 9 * u, height: 12 * u))
        ctx.setFillColor(ruleSmall)
        for (row, len) in [(11, 5), (9, 5), (7, 5), (5, 3)] as [(CGFloat, CGFloat)] {
            ctx.fill(CGRect(x: 7 * u, y: row * u, width: len * u, height: u))
        }
        ctx.setFillColor(ringColor)
        for row in [12, 8, 4] as [CGFloat] {
            ctx.fill(CGRect(x: 3 * u, y: row * u, width: 3 * u, height: u))
        }
    } else if pixels <= 32 {
        ctx.setFillColor(paper)
        ctx.fill(CGRect(x: 9 * u, y: 5 * u, width: 15 * u, height: 22 * u))
        ctx.setFillColor(ruleSmall)
        for (row, len) in [(21, 8), (17, 8), (13, 8), (9, 5)] as [(CGFloat, CGFloat)] {
            ctx.fill(CGRect(x: 14 * u, y: row * u, width: len * u, height: 2 * u))
        }
        ctx.setFillColor(ringColor)
        for row in [22, 15, 8] as [CGFloat] {
            ctx.fill(CGRect(x: 7 * u, y: row * u, width: 5 * u, height: 2 * u))
        }
    } else {
        let sheet = CGRect(x: 308, y: 172, width: 460, height: 680)
        // A single soft shadow keeps the sheet off the field without shading.
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -10 / u), blur: 28 / u, color: rgb(0x0B3D66, 0.18))
        fillRounded(ctx, sheet, 44, paper)
        ctx.restoreGState()

        for (i, frac) in [1.0, 1.0, 1.0, 0.6].enumerated() {
            let y = sheet.maxY - 200 - CGFloat(i) * 110
            let full: CGFloat = 290
            fillRounded(ctx, CGRect(x: sheet.minX + 110, y: y - 15, width: full * frac, height: 30), 15, ruleColor)
        }
        for i in 0..<3 {
            let y = sheet.maxY - 150 - CGFloat(i) * 190
            fillRounded(ctx, CGRect(x: sheet.minX - 50, y: y - 22, width: 130, height: 44), 22, ringColor)
        }
    }
}

// MARK: - Rendering

func makeContext(_ w: Int, _ h: Int) -> CGContext {
    let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.interpolationQuality = .high
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    return ctx
}

func renderIcon(pixels: Int) -> CGImage {
    let ctx = makeContext(pixels, pixels)
    let s = CGFloat(pixels) / canvas
    ctx.scaleBy(x: s, y: s)
    drawIcon(ctx, pixels: pixels)
    return ctx.makeImage()!
}

func writePNG(_ image: CGImage, to url: URL) {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        fatalError("cannot create \(url.path)")
    }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else { fatalError("cannot write \(url.path)") }
}

/// Approximates the system mask (squircle over the whole tile) for previews.
func masked(_ img: CGImage, in rect: CGRect, ctx: CGContext) {
    ctx.saveGState()
    ctx.addPath(squirclePath(rect, radius: rect.width * 0.225))
    ctx.clip()
    ctx.draw(img, in: rect)
    ctx.restoreGState()
}

/// Size sheet: each size masked at 1:1 pixels and again magnified
/// (nearest-neighbour) so small renditions can be inspected.
func renderSheet(background: CGColor) -> CGImage {
    let sizes = [16, 32, 64, 128]
    let pad = 40
    let cell = 256
    let w = sizes.count * (cell + pad) + pad
    let topRow = 128 + pad * 2
    let h = topRow + cell + pad
    let ctx = makeContext(w, h)
    ctx.setFillColor(background)
    ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
    ctx.interpolationQuality = CGInterpolationQuality.none

    for (i, size) in sizes.enumerated() {
        let img = renderIcon(pixels: size)
        let cx = pad + i * (cell + pad) + cell / 2
        masked(img, in: CGRect(x: cx - size / 2, y: h - topRow + pad + (128 - size) / 2, width: size, height: size), ctx: ctx)
        let z = min(cell, size * 4)
        ctx.draw(img, in: CGRect(x: cx - z / 2, y: pad + (cell - z) / 2, width: z, height: z))
    }
    return ctx.makeImage()!
}

// MARK: - Main

var args = Array(CommandLine.arguments.dropFirst())
var previewDir: String?
var keepIconset = false
if let i = args.firstIndex(of: "--keep-iconset") {
    keepIconset = true
    args.remove(at: i)
}
if let i = args.firstIndex(of: "--preview") {
    guard i + 1 < args.count else { fatalError("--preview needs a directory") }
    previewDir = args[i + 1]
    args.removeSubrange(i...(i + 1))
}
guard args.count == 1 else {
    FileHandle.standardError.write("usage: swift make-icon.swift <output-dir> [--keep-iconset] [--preview <dir>]\n".data(using: .utf8)!)
    exit(2)
}

let fm = FileManager.default
let outDir = URL(fileURLWithPath: args[0], isDirectory: true)
let iconset = outDir.appendingPathComponent("AppIcon.iconset", isDirectory: true)
try? fm.removeItem(at: iconset)
try fm.createDirectory(at: iconset, withIntermediateDirectories: true)

for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = scale == 1 ? "icon_\(base)x\(base).png" : "icon_\(base)x\(base)@2x.png"
        writePNG(renderIcon(pixels: base * scale), to: iconset.appendingPathComponent(name))
    }
}

let icns = outDir.appendingPathComponent("AppIcon.icns")
let proc = Process()
proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
proc.arguments = ["-c", "icns", iconset.path, "-o", icns.path]
try proc.run()
proc.waitUntilExit()
guard proc.terminationStatus == 0 else { fatalError("iconutil failed (\(proc.terminationStatus))") }
if !keepIconset { try fm.removeItem(at: iconset) }
print("Wrote \(icns.path)")

if let previewDir {
    let p = URL(fileURLWithPath: previewDir, isDirectory: true)
    try fm.createDirectory(at: p, withIntermediateDirectories: true)
    let full = renderIcon(pixels: 1024)
    writePNG(full, to: p.appendingPathComponent("icon-1024.png"))
    let m = makeContext(1024, 1024)
    masked(full, in: CGRect(x: 0, y: 0, width: 1024, height: 1024), ctx: m)
    writePNG(m.makeImage()!, to: p.appendingPathComponent("icon-1024-masked.png"))
    writePNG(renderSheet(background: rgb(0xF2F2F2)), to: p.appendingPathComponent("sheet-light.png"))
    writePNG(renderSheet(background: rgb(0x1E1E1E)), to: p.appendingPathComponent("sheet-dark.png"))
    print("Wrote previews to \(p.path)")
}
