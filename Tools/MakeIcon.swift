#!/usr/bin/env swift
// Generates Resources/Spacebar.icns — a grid of desktops with one lit.
import AppKit
import CoreGraphics
import Foundation

let srgb = CGColorSpace(name: CGColorSpace.sRGB)!
func c(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 255)/255, green: CGFloat((hex >> 8) & 255)/255,
            blue: CGFloat(hex & 255)/255, alpha: a)
}
/// Apple's continuous corner: straight edges with curvature easing into them.
func squircle(_ r: CGRect, _ radius: CGFloat) -> CGPath {
    let k = min(radius, min(r.width, r.height) / 2 / 1.52866483)
    let p = CGMutablePath()
    let A: CGFloat = 1.52866483, B: CGFloat = 1.08849323, C: CGFloat = 0.86840689
    let D: CGFloat = 0.63149379, E: CGFloat = 0.37282992, F: CGFloat = 0.16905955, G: CGFloat = 0.07491139
    let l = r.minX, t = r.minY, rt = r.maxX, b = r.maxY
    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
    p.move(to: pt(l + A*k, t)); p.addLine(to: pt(rt - A*k, t))
    p.addCurve(to: pt(rt - D*k, t + G*k), control1: pt(rt - B*k, t), control2: pt(rt - C*k, t))
    p.addCurve(to: pt(rt - G*k, t + D*k), control1: pt(rt - E*k, t + F*k), control2: pt(rt - F*k, t + E*k))
    p.addCurve(to: pt(rt, t + A*k), control1: pt(rt, t + C*k), control2: pt(rt, t + B*k))
    p.addLine(to: pt(rt, b - A*k))
    p.addCurve(to: pt(rt - G*k, b - D*k), control1: pt(rt, b - B*k), control2: pt(rt, b - C*k))
    p.addCurve(to: pt(rt - D*k, b - G*k), control1: pt(rt - F*k, b - E*k), control2: pt(rt - E*k, b - F*k))
    p.addCurve(to: pt(rt - A*k, b), control1: pt(rt - C*k, b), control2: pt(rt - B*k, b))
    p.addLine(to: pt(l + A*k, b))
    p.addCurve(to: pt(l + D*k, b - G*k), control1: pt(l + B*k, b), control2: pt(l + C*k, b))
    p.addCurve(to: pt(l + G*k, b - D*k), control1: pt(l + E*k, b - F*k), control2: pt(l + F*k, b - E*k))
    p.addCurve(to: pt(l, b - A*k), control1: pt(l, b - C*k), control2: pt(l, b - B*k))
    p.addLine(to: pt(l, t + A*k))
    p.addCurve(to: pt(l + G*k, t + D*k), control1: pt(l, t + B*k), control2: pt(l, t + C*k))
    p.addCurve(to: pt(l + D*k, t + G*k), control1: pt(l + F*k, t + E*k), control2: pt(l + E*k, t + F*k))
    p.addCurve(to: pt(l + A*k, t), control1: pt(l + C*k, t), control2: pt(l + B*k, t))
    p.closeSubpath(); return p
}
func round(_ r: CGRect, _ rad: CGFloat) -> CGPath { CGPath(roundedRect: r, cornerWidth: rad, cornerHeight: rad, transform: nil) }

func draw(_ size: Int) -> Data? {
    let s = CGFloat(size)
    guard let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
        bytesPerRow: 0, space: srgb, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    ctx.setAllowsAntialiasing(true)
    let m = s * 100/1024
    let tile = CGRect(x: m, y: m*1.2, width: s - m*2, height: s - m*2)
    let body = squircle(tile, tile.width * 185.4/824)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -s*0.014), blur: s*0.032, color: c(0x000000, 0.45))
    ctx.addPath(body); ctx.setFillColor(c(0x14141A)); ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState(); ctx.addPath(body); ctx.clip()
    if let g = CGGradient(colorsSpace: srgb, colors: [c(0x3A3A46), c(0x14141A)] as CFArray, locations: [0,1]) {
        ctx.drawLinearGradient(g, start: CGPoint(x: tile.midX, y: tile.maxY), end: CGPoint(x: tile.midX, y: tile.minY), options: [])
    }

    // Four desktops; the active one lit.
    let pad = tile.width * 0.16
    let gap = tile.width * 0.055
    let cell = (tile.width - pad*2 - gap) / 2
    for row in 0..<2 {
        for col in 0..<2 {
            let x = tile.minX + pad + CGFloat(col) * (cell + gap)
            let y = tile.maxY - pad - cell - CGFloat(row) * (cell + gap)
            let r = CGRect(x: x, y: y, width: cell, height: cell * 0.72)
            let active = (row == 0 && col == 0)
            ctx.setFillColor(active ? c(0x4D96FF) : c(0xFFFFFF, 0.16))
            ctx.addPath(round(r, cell * 0.14)); ctx.fillPath()
            if active {
                ctx.setStrokeColor(c(0xFFFFFF, 0.85)); ctx.setLineWidth(max(1, s*0.006))
                ctx.addPath(round(r.insetBy(dx: s*0.004, dy: s*0.004), cell*0.13)); ctx.strokePath()
            }
        }
    }
    ctx.restoreGState()

    ctx.saveGState(); ctx.addPath(body); ctx.clip()
    ctx.setLineWidth(max(1, s*0.006))
    ctx.addPath(squircle(tile.insetBy(dx: s*0.0025, dy: s*0.0025), tile.width*185.4/824))
    ctx.replacePathWithStrokedPath(); ctx.clip()
    if let g = CGGradient(colorsSpace: srgb, colors: [c(0xFFFFFF,0.34), c(0xFFFFFF,0.03)] as CFArray, locations: [0,1]) {
        ctx.drawLinearGradient(g, start: CGPoint(x: tile.midX, y: tile.maxY), end: CGPoint(x: tile.midX, y: tile.minY), options: [])
    }
    ctx.restoreGState()

    guard let img = ctx.makeImage() else { return nil }
    let rep = NSBitmapImageRep(cgImage: img); rep.size = NSSize(width: s, height: s)
    return rep.representation(using: .png, properties: [:])
}

let out = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Resources/Spacebar.iconset")
try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
let sizes: [(Int, String)] = [(16,"16x16"),(32,"16x16@2x"),(32,"32x32"),(64,"32x32@2x"),
                              (128,"128x128"),(256,"128x128@2x"),(256,"256x256"),(512,"256x256@2x"),
                              (512,"512x512"),(1024,"512x512@2x")]
for (px, name) in sizes {
    guard let d = draw(px) else { continue }
    try d.write(to: out.appendingPathComponent("icon_\(name).png"))
}
print("wrote \(out.path)")
