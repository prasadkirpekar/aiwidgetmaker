import Foundation
import CoreGraphics
import AppKit
import ImageIO
import UniformTypeIdentifiers

let root = "/Users/prasad/Documents/Projects/AIWidgetMaker/promo"
let caps = "\(root)/captures"
let out = "\(root)/assets"
try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)

func loadCG(_ path: String) -> CGImage {
    let url = URL(fileURLWithPath: path)
    let src = CGImageSourceCreateWithURL(url as CFURL, nil)!
    return CGImageSourceCreateImageAtIndex(src, 0, nil)!
}

func savePNG(_ img: CGImage, _ path: String) {
    let url = URL(fileURLWithPath: path)
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, img, nil)
    CGImageDestinationFinalize(dest)
}

func makeCtx(_ w: Int, _ h: Int) -> CGContext {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    return CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}

func roundedRectPath(_ rect: CGRect, radius: CGFloat) -> CGPath {
    // Smooth squircle-style approximation using CGPath roundedRect (clean on iOS geometry)
    return CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func cropRounded(_ img: CGImage, rect: CGRect, radius: CGFloat, destPath: String, padShadow: CGFloat = 0, shadowOpacity: CGFloat = 0.28, shadowBlur: CGFloat = 28, shadowY: CGFloat = -14) {
    // CGImage.cropping uses top-left origin!
    let cropped = img.cropping(to: rect)!
    let w = Int(rect.width), h = Int(rect.height)
    let cw = w + Int(padShadow * 2), ch = h + Int(padShadow * 2)
    let ctx = makeCtx(cw, ch)
    let drawRect = CGRect(x: padShadow, y: padShadow, width: CGFloat(w), height: CGFloat(h))
    let path = roundedRectPath(drawRect, radius: radius)
    if padShadow > 0 && shadowOpacity > 0 {
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: shadowY), blur: shadowBlur, color: CGColor(red: 0, green: 0, blue: 0, alpha: shadowOpacity))
        ctx.addPath(path)
        ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        ctx.fillPath()
        ctx.restoreGState()
    }
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    ctx.draw(cropped, in: drawRect)
    ctx.restoreGState()
    // Subtle hairline specular border
    ctx.saveGState()
    ctx.addPath(roundedRectPath(drawRect.insetBy(dx: 0.75, dy: 0.75), radius: max(1, radius - 0.75)))
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.14))
    ctx.setLineWidth(1.5)
    ctx.strokePath()
    ctx.restoreGState()
    savePNG(ctx.makeImage()!, destPath)
}

func makeIcon(_ srcPath: String, _ destPath: String, size: Int = 512) {
    let img = loadCG(srcPath)
    let ctx = makeCtx(size, size)
    let r = CGRect(x: 0, y: 0, width: size, height: size)
    let radius = CGFloat(size) * 0.2237 // Apple icon squircle ratio
    ctx.addPath(roundedRectPath(r, radius: radius))
    ctx.clip()
    ctx.interpolationQuality = .high
    ctx.draw(img, in: r)
    savePNG(ctx.makeImage()!, destPath)
}

func detectCard(_ img: CGImage, approx: CGRect, bgRGB: (Int, Int, Int), tol: Int = 18) -> CGRect {
    let w = img.width, h = img.height
    var data = [UInt8](repeating: 0, count: w * h * 4)
    let cs = CGColorSpaceCreateDeviceRGB()
    let ctx = CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
    let x0 = max(0, Int(approx.minX)), x1 = min(w - 1, Int(approx.maxX))
    let y0 = max(0, Int(approx.minY)), y1 = min(h - 1, Int(approx.maxY))
    var minX = x1, maxX = x0, minY = y1, maxY = y0
    for y in y0...y1 {
        for x in x0...x1 {
            let i = (y * w + x) * 4
            let d = abs(Int(data[i]) - bgRGB.0) + abs(Int(data[i+1]) - bgRGB.1) + abs(Int(data[i+2]) - bgRGB.2)
            if d > tol {
                if x < minX { minX = x }
                if x > maxX { maxX = x }
                if y < minY { minY = y }
                if y > maxY { maxY = y }
            }
        }
    }
    return CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
}

func radialGlow(_ destPath: String, w: Int = 1080, h: Int = 1920, r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat, cx: CGFloat = 0.5, cy: CGFloat = 0.5, radius: CGFloat = 780) {
    let ctx = makeCtx(w, h)
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let colors = [
        CGColor(colorSpace: cs, components: [r, g, b, a])!,
        CGColor(colorSpace: cs, components: [r, g, b, a * 0.35])!,
        CGColor(colorSpace: cs, components: [r, g, b, 0])!
    ] as CFArray
    let grad = CGGradient(colorsSpace: cs, colors: colors, locations: [0, 0.42, 1])!
    let pt = CGPoint(x: CGFloat(w) * cx, y: CGFloat(h) * cy)
    ctx.drawRadialGradient(grad, startCenter: pt, startRadius: 0, endCenter: pt, endRadius: radius, options: [.drawsAfterEndLocation])
    savePNG(ctx.makeImage()!, destPath)
}

func linearBG(_ destPath: String, w: Int = 1080, h: Int = 1920, top: [CGFloat], mid: [CGFloat], bot: [CGFloat]) {
    let ctx = makeCtx(w, h)
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let colors = [
        CGColor(colorSpace: cs, components: top)!,
        CGColor(colorSpace: cs, components: mid)!,
        CGColor(colorSpace: cs, components: bot)!
    ] as CFArray
    let grad = CGGradient(colorsSpace: cs, colors: colors, locations: [0, 0.52, 1])!
    ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: CGFloat(h)), end: CGPoint(x: 0, y: 0), options: [])
    // subtle diagonal ambient light
    let specColors = [
        CGColor(colorSpace: cs, components: [1, 1, 1, 0.055])!,
        CGColor(colorSpace: cs, components: [1, 1, 1, 0])!
    ] as CFArray
    let spec = CGGradient(colorsSpace: cs, colors: specColors, locations: [0, 1])!
    ctx.drawRadialGradient(spec, startCenter: CGPoint(x: 540, y: 1220), startRadius: 0, endCenter: CGPoint(x: 540, y: 1220), endRadius: 900, options: [])
    savePNG(ctx.makeImage()!, destPath)
}

func makeIPhoneFrame(_ destPath: String, screenW: CGFloat = 620, screenH: CGFloat = 1348) {
    // Creates a sleek floating titanium bezel with transparent screen hole, side buttons, Dynamic Island, and soft shadow
    let bezel: CGFloat = 18
    let pad: CGFloat = 90
    let bodyW = screenW + bezel * 2
    let bodyH = screenH + bezel * 2
    let cw = Int(bodyW + pad * 2)
    let ch = Int(bodyH + pad * 2)
    let ctx = makeCtx(cw, ch)
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!

    let bodyRect = CGRect(x: pad, y: pad, width: bodyW, height: bodyH)
    let outerR: CGFloat = 96
    let innerR: CGFloat = 80
    let screenRect = CGRect(x: pad + bezel, y: pad + bezel, width: screenW, height: screenH)

    // Soft studio drop shadow
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -26), blur: 52, color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.55))
    ctx.addPath(roundedRectPath(bodyRect, radius: outerR))
    ctx.setFillColor(CGColor(red: 0.1, green: 0.11, blue: 0.13, alpha: 1))
    ctx.fillPath()
    ctx.restoreGState()

    // Side buttons (subtle metallic titanium)
    let btnColor = CGColor(red: 0.34, green: 0.36, blue: 0.40, alpha: 1)
    ctx.setFillColor(btnColor)
    ctx.fill(CGRect(x: pad - 4, y: pad + 920, width: 5, height: 64)) // action
    ctx.fill(CGRect(x: pad - 4, y: pad + 780, width: 5, height: 108)) // vol up
    ctx.fill(CGRect(x: pad - 4, y: pad + 650, width: 5, height: 108)) // vol down
    ctx.fill(CGRect(x: pad + bodyW - 1, y: pad + 740, width: 5, height: 152)) // power

    // Metallic titanium body frame
    ctx.saveGState()
    ctx.addPath(roundedRectPath(bodyRect, radius: outerR))
    ctx.clip()
    let grad = CGGradient(colorsSpace: cs, colors: [
        CGColor(colorSpace: cs, components: [0.36, 0.38, 0.42, 1])!,
        CGColor(colorSpace: cs, components: [0.16, 0.17, 0.20, 1])!,
        CGColor(colorSpace: cs, components: [0.24, 0.26, 0.30, 1])!,
        CGColor(colorSpace: cs, components: [0.10, 0.11, 0.13, 1])!
    ] as CFArray, locations: [0, 0.3, 0.72, 1])!
    ctx.drawLinearGradient(grad, start: CGPoint(x: bodyRect.minX, y: bodyRect.maxY), end: CGPoint(x: bodyRect.maxX, y: bodyRect.minY), options: [])
    ctx.restoreGState()

    // Inner black bezel edge
    ctx.saveGState()
    ctx.addPath(roundedRectPath(bodyRect.insetBy(dx: 5, dy: 5), radius: outerR - 5))
    ctx.setFillColor(CGColor(red: 0.03, green: 0.03, blue: 0.04, alpha: 1))
    ctx.fillPath()
    ctx.restoreGState()

    // Punch transparent cutout for the real iPhone screenshot
    ctx.saveGState()
    ctx.setBlendMode(.clear)
    ctx.addPath(roundedRectPath(screenRect, radius: innerR))
    ctx.fillPath()
    ctx.restoreGState()

    // Dynamic Island pill (top center, sits right above status bar content)
    let diW: CGFloat = 178, diH: CGFloat = 50
    let diRect = CGRect(x: screenRect.midX - diW / 2, y: screenRect.maxY - 18 - diH, width: diW, height: diH)
    ctx.saveGState()
    ctx.addPath(roundedRectPath(diRect, radius: diH / 2))
    ctx.setFillColor(CGColor(red: 0.01, green: 0.01, blue: 0.015, alpha: 1))
    ctx.fillPath()
    // Subtle lens glint
    ctx.setFillColor(CGColor(red: 0.12, green: 0.18, blue: 0.30, alpha: 0.7))
    ctx.fillEllipse(in: CGRect(x: diRect.maxX - 36, y: diRect.midY - 7, width: 14, height: 14))
    ctx.restoreGState()

    // Fine outer specular rim highlight
    ctx.saveGState()
    ctx.addPath(roundedRectPath(bodyRect.insetBy(dx: 1, dy: 1), radius: outerR - 1))
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.28))
    ctx.setLineWidth(2)
    ctx.strokePath()
    ctx.restoreGState()

    savePNG(ctx.makeImage()!, destPath)
}

func makeSlotPulse(_ destPath: String, size: Int = 520) {
    let ctx = makeCtx(size, size)
    let inset: CGFloat = 24
    let r = CGRect(x: inset, y: inset, width: CGFloat(size) - inset * 2, height: CGFloat(size) - inset * 2)
    let path = roundedRectPath(r, radius: 98)
    // Frosted glass interior
    ctx.saveGState()
    ctx.addPath(path)
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.16))
    ctx.fillPath()
    ctx.restoreGState()
    // Luminous dashed outline
    ctx.saveGState()
    ctx.addPath(path)
    ctx.setStrokeColor(CGColor(red: 0.85, green: 0.98, blue: 0.62, alpha: 0.95))
    ctx.setLineWidth(6)
    ctx.setLineDash(phase: 0, lengths: [22, 16])
    ctx.strokePath()
    ctx.restoreGState()
    // Subtle plus spark in center
    let cx = CGFloat(size) / 2, cy = CGFloat(size) / 2
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.90))
    ctx.addPath(roundedRectPath(CGRect(x: cx - 34, y: cy - 4, width: 68, height: 8), radius: 4))
    ctx.fillPath()
    ctx.addPath(roundedRectPath(CGRect(x: cx - 4, y: cy - 34, width: 8, height: 68), radius: 4))
    ctx.fillPath()
    savePNG(ctx.makeImage()!, destPath)
}

func makeTapRing(_ destPath: String, size: Int = 260) {
    let ctx = makeCtx(size, size)
    let c = CGFloat(size) / 2
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.95))
    ctx.setLineWidth(8)
    ctx.strokeEllipse(in: CGRect(x: c - 90, y: c - 90, width: 180, height: 180))
    ctx.setFillColor(CGColor(red: 0.85, green: 0.98, blue: 0.62, alpha: 0.34))
    ctx.fillEllipse(in: CGRect(x: c - 68, y: c - 68, width: 136, height: 136))
    savePNG(ctx.makeImage()!, destPath)
}

func makePhoneScreen(_ srcPath: String, _ destPath: String, w: Int = 620, h: Int = 1348) {
    let img = loadCG(srcPath)
    let ctx = makeCtx(w, h)
    let r = CGRect(x: 0, y: 0, width: w, height: h)
    ctx.addPath(roundedRectPath(r, radius: 80))
    ctx.clip()
    ctx.interpolationQuality = .high
    ctx.draw(img, in: r)
    savePNG(ctx.makeImage()!, destPath)
}

// 1. Backdrops & ambient glows
linearBG("\(out)/bg_obsidian.png", top: [0.045, 0.055, 0.085, 1], mid: [0.06, 0.075, 0.11, 1], bot: [0.03, 0.038, 0.058, 1])
linearBG("\(out)/bg_porcelain.png", top: [0.97, 0.975, 0.99, 1], mid: [0.945, 0.95, 0.972, 1], bot: [0.915, 0.925, 0.955, 1])
radialGlow("\(out)/glow_cobalt.png", r: 0.13, g: 0.39, b: 0.95, a: 0.62, cx: 0.5, cy: 0.5, radius: 680)
radialGlow("\(out)/glow_lime.png", r: 0.78, g: 0.98, b: 0.45, a: 0.48, cx: 0.5, cy: 0.5, radius: 560)
radialGlow("\(out)/glow_emerald.png", r: 0.06, g: 0.72, b: 0.52, a: 0.52, cx: 0.5, cy: 0.5, radius: 620)
radialGlow("\(out)/glow_terra.png", r: 0.88, g: 0.45, b: 0.30, a: 0.52, cx: 0.5, cy: 0.5, radius: 620)
radialGlow("\(out)/glow_iris.png", r: 0.32, g: 0.48, b: 0.98, a: 0.56, cx: 0.5, cy: 0.5, radius: 620)

// 2. Icons & Hardware bezel & FX sprites
makeIcon("/Users/prasad/Documents/Projects/AIWidgetMaker/AIWidgetMaker/Assets.xcassets/AppIcon.appiconset/AppIcon-Dark-1024.png", "\(out)/icon_dark.png", size: 512)
makeIcon("/Users/prasad/Documents/Projects/AIWidgetMaker/AIWidgetMaker/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png", "\(out)/icon_light.png", size: 512)
makeIPhoneFrame("\(out)/iphone_frame.png", screenW: 620, screenH: 1348)
makeSlotPulse("\(out)/slot_pulse.png", size: 520)
makeTapRing("\(out)/tap_ring.png", size: 260)

// 3. Full phone screens (rounded to match titanium bezel inner cutout)
let screenMap: [(String, String)] = [
    ("01_onboarding.png", "screen_onboarding.png"),
    ("02_home.png", "screen_studio.png"),
    ("03_templates.png", "screen_templates.png"),
    ("03b_templates_mid.png", "screen_templates_mid.png"),
    ("04_customize_M.png", "screen_custom_S.png"),
    ("04b_hydration_M_5.png", "screen_custom_M.png"),
    ("04c_hydration_L_5.png", "screen_custom_L.png"),
    ("04d_hydration_L_dark.png", "screen_custom_L_dark.png"),
    ("07_springboard.png", "screen_homescreen.png")
]
for (src, dst) in screenMap {
    makePhoneScreen("\(caps)/\(src)", "\(out)/\(dst)", w: 620, h: 1348)
}

// 4. Exact Hydration Ring widget cards (with crisp rounded corners + soft studio shadow padding)
cropRounded(loadCG("\(caps)/04_customize_M.png"), rect: CGRect(x: 348, y: 997, width: 510, height: 510), radius: 74, destPath: "\(out)/water_S_5.png", padShadow: 38, shadowOpacity: 0.34, shadowBlur: 24, shadowY: -12)
cropRounded(loadCG("\(caps)/04e_hydration_S_6.png"), rect: CGRect(x: 348, y: 997, width: 510, height: 510), radius: 74, destPath: "\(out)/water_S_6.png", padShadow: 38, shadowOpacity: 0.34, shadowBlur: 24, shadowY: -12)
cropRounded(loadCG("\(caps)/04b_hydration_M_5.png"), rect: CGRect(x: 60, y: 995, width: 1086, height: 514), radius: 74, destPath: "\(out)/water_M_5.png", padShadow: 38, shadowOpacity: 0.34, shadowBlur: 24, shadowY: -12)
cropRounded(loadCG("\(caps)/04c_hydration_L_5.png"), rect: CGRect(x: 123, y: 772, width: 960, height: 960), radius: 74, destPath: "\(out)/water_L_5.png", padShadow: 38, shadowOpacity: 0.36, shadowBlur: 28, shadowY: -14)
cropRounded(loadCG("\(caps)/04d_hydration_L_dark.png"), rect: CGRect(x: 123, y: 772, width: 960, height: 960), radius: 74, destPath: "\(out)/water_L_dark.png", padShadow: 38, shadowOpacity: 0.45, shadowBlur: 32, shadowY: -16)

// Also tight shadowless Small 5/8 and 6/8 specifically for snapping seamlessly onto the Home Screen slot
cropRounded(loadCG("\(caps)/04_customize_M.png"), rect: CGRect(x: 348, y: 997, width: 510, height: 510), radius: 76, destPath: "\(out)/water_S_5_tight.png", padShadow: 0)
cropRounded(loadCG("\(caps)/04e_hydration_S_6.png"), rect: CGRect(x: 348, y: 997, width: 510, height: 510), radius: 76, destPath: "\(out)/water_S_6_tight.png", padShadow: 0)

// 5. Crisp Bento template cards for the 2.5D parallax cascade!
let t1 = loadCG("\(caps)/03_templates.png")
let t2 = loadCG("\(caps)/03b_templates_mid.png")
let bgGray = (242, 242, 247) // iOS systemGroupedBackground

let stoicBox = CGRect(x: 61, y: 1003, width: 1084, height: 391)
let pomoBox = CGRect(x: 622, y: 1438, width: 523, height: 523)
let weekendBox = CGRect(x: 61, y: 581, width: 523, height: 523)
let pauseBox = CGRect(x: 622, y: 581, width: 523, height: 523)
let coffeeBox = CGRect(x: 61, y: 1149, width: 1084, height: 394)
let savingsBox = CGRect(x: 61, y: 1598, width: 523, height: 523)
let focusBox = CGRect(x: 622, y: 1598, width: 523, height: 523)

print("Detected boxes:")
print("  stoic:", stoicBox)
print("  pomo:", pomoBox)
print("  weekend:", weekendBox)
print("  pause:", pauseBox)
print("  coffee:", coffeeBox)
print("  savings:", savingsBox)
print("  focus:", focusBox)

cropRounded(t1, rect: stoicBox, radius: 64, destPath: "\(out)/card_stoic.png", padShadow: 34, shadowOpacity: 0.35, shadowBlur: 24, shadowY: -12)
cropRounded(t1, rect: pomoBox, radius: 64, destPath: "\(out)/card_pomodoro.png", padShadow: 34, shadowOpacity: 0.35, shadowBlur: 24, shadowY: -12)
cropRounded(t2, rect: weekendBox, radius: 64, destPath: "\(out)/card_weekend.png", padShadow: 34, shadowOpacity: 0.35, shadowBlur: 24, shadowY: -12)
cropRounded(t2, rect: pauseBox, radius: 64, destPath: "\(out)/card_pause.png", padShadow: 34, shadowOpacity: 0.30, shadowBlur: 22, shadowY: -10)
cropRounded(t2, rect: coffeeBox, radius: 64, destPath: "\(out)/card_coffee.png", padShadow: 34, shadowOpacity: 0.38, shadowBlur: 24, shadowY: -12)
cropRounded(t2, rect: savingsBox, radius: 64, destPath: "\(out)/card_savings.png", padShadow: 34, shadowOpacity: 0.32, shadowBlur: 22, shadowY: -10)
cropRounded(t2, rect: focusBox, radius: 64, destPath: "\(out)/card_focus.png", padShadow: 34, shadowOpacity: 0.32, shadowBlur: 22, shadowY: -10)

// 6. Clean Apple-style Studio Prompt Composer card background (for live typing!)
do {
    let cw = 900, ch = 220
    let ctx = makeCtx(cw, ch)
    let r = CGRect(x: 24, y: 24, width: CGFloat(cw) - 48, height: CGFloat(ch) - 48)
    let p = roundedRectPath(r, radius: 46)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.38))
    ctx.addPath(p)
    ctx.setFillColor(CGColor(red: 0.99, green: 0.99, blue: 1.0, alpha: 0.98))
    ctx.fillPath()
    ctx.restoreGState()
    ctx.addPath(roundedRectPath(r.insetBy(dx: 1.5, dy: 1.5), radius: 44.5))
    ctx.setStrokeColor(CGColor(red: 0.12, green: 0.36, blue: 0.90, alpha: 0.38))
    ctx.setLineWidth(3)
    ctx.strokePath()
    // Send circle button (cobalt)
    let sendRect = CGRect(x: r.maxX - 96, y: r.midY - 34, width: 68, height: 68)
    ctx.setFillColor(CGColor(red: 0.11, green: 0.36, blue: 0.90, alpha: 1))
    ctx.fillEllipse(in: sendRect)
    // Up arrow inside send button
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    ctx.setLineWidth(6)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.move(to: CGPoint(x: sendRect.midX, y: sendRect.minY + 20))
    ctx.addLine(to: CGPoint(x: sendRect.midX, y: sendRect.maxY - 20))
    ctx.strokePath()
    ctx.move(to: CGPoint(x: sendRect.midX - 13, y: sendRect.maxY - 33))
    ctx.addLine(to: CGPoint(x: sendRect.midX, y: sendRect.maxY - 20))
    ctx.addLine(to: CGPoint(x: sendRect.midX + 13, y: sendRect.maxY - 33))
    ctx.strokePath()
    savePNG(ctx.makeImage()!, "\(out)/prompt_composer.png")
}

print("All assets built successfully!")
