import Foundation
import CoreGraphics
import CoreText
import AppKit
import ImageIO
import UniformTypeIdentifiers

let root = "/Users/prasad/Documents/Projects/AIWidgetMaker/promo"
let caps = "\(root)/captures"
let out = "\(root)/assets"
try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)

let SW = 900, SH = 1957  // crisp high-DPI screen canvas (matches 1206x2622 aspect!)
let SRC_W: CGFloat = 1206, SRC_H: CGFloat = 2622
let SCALE: CGFloat = CGFloat(SW) / SRC_W  // 0.74627

func loadCG(_ path: String) -> CGImage {
    CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil)!, 0, nil)!
}

func savePNG(_ img: CGImage, _ path: String) {
    let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, img, nil)
    CGImageDestinationFinalize(dest)
}

func makeCtx(_ w: Int, _ h: Int) -> CGContext {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    return CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}

func rgb(_ hex: Int, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255.0,
            green: CGFloat((hex >> 8) & 0xff) / 255.0,
            blue: CGFloat(hex & 0xff) / 255.0,
            alpha: a)
}

func rrect(_ r: CGRect, _ rad: CGFloat) -> CGPath {
    CGPath(roundedRect: r, cornerWidth: rad, cornerHeight: rad, transform: nil)
}

// Helper: draw using TOP-LEFT coordinates inside a 1206x2622 virtual canvas -> flipped into CG bottom-left!
func drawTopLeft(_ ctx: CGContext, w: Int, h: Int, body: (NSGraphicsContext) -> Void) {
    ctx.saveGState()
    ctx.translateBy(x: 0, y: CGFloat(h))
    ctx.scaleBy(x: 1, y: -1)
    let ns = NSGraphicsContext(cgContext: ctx, flipped: true)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = ns
    body(ns)
    NSGraphicsContext.restoreGraphicsState()
    ctx.restoreGState()
}

func nsColor(_ hex: Int, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255.0,
            green: CGFloat((hex >> 8) & 0xff) / 255.0,
            blue: CGFloat(hex & 0xff) / 255.0,
            alpha: a)
}

func drawText(_ text: String, x: CGFloat, y: CGFloat, w: CGFloat, size: CGFloat, weight: NSFont.Weight = .regular, color: NSColor, align: NSTextAlignment = .left, lineSpacing: CGFloat = 2) {
    let para = NSMutableParagraphStyle()
    para.alignment = align
    para.lineSpacing = lineSpacing
    let attrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: size, weight: weight),
        .foregroundColor: color,
        .paragraphStyle: para
    ]
    let str = NSAttributedString(string: text, attributes: attrs)
    str.draw(with: CGRect(x: x, y: y, width: w, height: 600), options: [.usesLineFragmentOrigin, .usesFontLeading])
}

func fillRR(_ rect: CGRect, radius: CGFloat, color: NSColor) {
    let p = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    color.setFill()
    p.fill()
}

func strokeRR(_ rect: CGRect, radius: CGFloat, color: NSColor, width: CGFloat) {
    let p = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    p.lineWidth = width
    color.setStroke()
    p.stroke()
}

func drawSpinner(cx: CGFloat, cy: CGFloat, r: CGFloat, color: NSColor, angleDeg: CGFloat) {
    let spokes = 8
    for i in 0..<spokes {
        let a = (CGFloat(i) * 360.0 / CGFloat(spokes) + angleDeg) * .pi / 180.0
        let alpha = CGFloat(0.18 + 0.82 * (Double(i) / Double(spokes - 1)))
        let p = NSBezierPath()
        p.move(to: CGPoint(x: cx + cos(a) * r * 0.45, y: cy + sin(a) * r * 0.45))
        p.line(to: CGPoint(x: cx + cos(a) * r, y: cy + sin(a) * r))
        p.lineWidth = max(3, r * 0.22)
        p.lineCapStyle = .round
        color.withAlphaComponent(alpha).setStroke()
        p.stroke()
    }
}

func drawCheckCircle(cx: CGFloat, cy: CGFloat, r: CGFloat, color: NSColor) {
    let oval = NSBezierPath(ovalIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
    color.setFill()
    oval.fill()
    let p = NSBezierPath()
    p.move(to: CGPoint(x: cx - r * 0.42, y: cy + r * 0.04))
    p.line(to: CGPoint(x: cx - r * 0.10, y: cy + r * 0.36))
    p.line(to: CGPoint(x: cx + r * 0.44, y: cy - r * 0.30))
    p.lineWidth = max(3, r * 0.22)
    p.lineCapStyle = .round
    p.lineJoinStyle = .round
    NSColor.white.setStroke()
    p.stroke()
}

func drawEmptyCircle(cx: CGFloat, cy: CGFloat, r: CGFloat, color: NSColor) {
    let oval = NSBezierPath(ovalIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
    oval.lineWidth = 4
    color.setStroke()
    oval.stroke()
}

func drawUpArrow(cx: CGFloat, cy: CGFloat, r: CGFloat, color: NSColor) {
    let p = NSBezierPath()
    p.move(to: CGPoint(x: cx, y: cy + r * 0.65))
    p.line(to: CGPoint(x: cx, y: cy - r * 0.65))
    p.move(to: CGPoint(x: cx - r * 0.55, y: cy - r * 0.10))
    p.line(to: CGPoint(x: cx, y: cy - r * 0.65))
    p.line(to: CGPoint(x: cx + r * 0.55, y: cy - r * 0.10))
    p.lineWidth = 8
    p.lineCapStyle = .round
    p.lineJoinStyle = .round
    color.setStroke()
    p.stroke()
}

func saveScaledPhone(_ src: CGImage, _ destPath: String, cornerR: CGFloat = 116) {
    let ctx = makeCtx(SW, SH)
    let r = CGRect(x: 0, y: 0, width: SW, height: SH)
    ctx.addPath(rrect(r, cornerR))
    ctx.clip()
    ctx.interpolationQuality = .high
    ctx.draw(src, in: r)
    savePNG(ctx.makeImage()!, destPath)
}

func makeIPhoneFrameHi(_ destPath: String) {
    let bezel: CGFloat = 26
    let pad: CGFloat = 110
    let bw = CGFloat(SW) + bezel * 2
    let bh = CGFloat(SH) + bezel * 2
    let cw = Int(bw + pad * 2), ch = Int(bh + pad * 2)
    let ctx = makeCtx(cw, ch)
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let body = CGRect(x: pad, y: pad, width: bw, height: bh)
    let screen = CGRect(x: pad + bezel, y: pad + bezel, width: CGFloat(SW), height: CGFloat(SH))
    let outerR: CGFloat = 138, innerR: CGFloat = 116

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -34), blur: 68, color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.60))
    ctx.addPath(rrect(body, outerR))
    ctx.setFillColor(rgb(0x181a1f))
    ctx.fillPath()
    ctx.restoreGState()

    // Side buttons
    ctx.setFillColor(rgb(0x525660))
    ctx.fill(CGRect(x: pad - 6, y: pad + 1340, width: 7, height: 92))
    ctx.fill(CGRect(x: pad - 6, y: pad + 1140, width: 7, height: 156))
    ctx.fill(CGRect(x: pad - 6, y: pad + 950, width: 7, height: 156))
    ctx.fill(CGRect(x: pad + bw - 1, y: pad + 1080, width: 7, height: 220))

    // Titanium body rim gradient
    ctx.saveGState()
    ctx.addPath(rrect(body, outerR))
    ctx.clip()
    let grad = CGGradient(colorsSpace: cs, colors: [
        rgb(0x606570), rgb(0x282b33), rgb(0x3e424c), rgb(0x17191e)
    ] as CFArray, locations: [0, 0.3, 0.72, 1])!
    ctx.drawLinearGradient(grad, start: CGPoint(x: body.minX, y: body.maxY), end: CGPoint(x: body.maxX, y: body.minY), options: [])
    ctx.restoreGState()

    // Inner black bezel
    ctx.addPath(rrect(body.insetBy(dx: 7, dy: 7), outerR - 7))
    ctx.setFillColor(rgb(0x07080a))
    ctx.fillPath()

    // Punch transparent screen cutout
    ctx.saveGState()
    ctx.setBlendMode(.clear)
    ctx.addPath(rrect(screen, innerR))
    ctx.fillPath()
    ctx.restoreGState()

    // Dynamic Island pill
    let diW: CGFloat = 258, diH: CGFloat = 72
    let diRect = CGRect(x: screen.midX - diW / 2, y: screen.maxY - 26 - diH, width: diW, height: diH)
    ctx.addPath(rrect(diRect, diH / 2))
    ctx.setFillColor(rgb(0x020204))
    ctx.fillPath()
    ctx.setFillColor(rgb(0x1e2e4f, 0.75))
    ctx.fillEllipse(in: CGRect(x: diRect.maxX - 52, y: diRect.midY - 10, width: 20, height: 20))

    // Fine rim specular
    ctx.addPath(rrect(body.insetBy(dx: 1.5, dy: 1.5), outerR - 1.5))
    ctx.setStrokeColor(rgb(0xffffff, 0.28))
    ctx.setLineWidth(3)
    ctx.strokePath()
    savePNG(ctx.makeImage()!, destPath)
}

let rawStudio = loadCG("\(caps)/02_home.png")
let rawHome = loadCG("\(caps)/07_springboard.png")
let rawTemplates = loadCG("\(caps)/03_templates.png")
let rawTemplatesMid = loadCG("\(caps)/03b_templates_mid.png")
let rawWaterS = loadCG("\(caps)/04_customize_M.png").cropping(to: CGRect(x: 348, y: 997, width: 510, height: 510))!

// 1. High-DPI Titanium Frame & real screens
makeIPhoneFrameHi("\(out)/v2_iphone_frame.png")
saveScaledPhone(rawHome, "\(out)/v2_screen_homescreen.png")
saveScaledPhone(rawStudio, "\(out)/v2_screen_studio_empty.png")
saveScaledPhone(rawTemplates, "\(out)/v2_screen_templates.png")
saveScaledPhone(rawTemplatesMid, "\(out)/v2_screen_templates_mid.png")

// Helper: draw clean native Studio bottom dock inside 1206x2622 virtual canvas
func drawStudioDockActive(placeholderCleared: Bool, generating: Bool, sendCobalt: Bool, angle: CGFloat = 0, promptInside: String = "") {
    let dock = CGRect(x: 62, y: 1988, width: 1082, height: 326)
    // Clear inner text area if needed
    if placeholderCleared {
        fillRR(CGRect(x: 84, y: 2012, width: 1020, height: 140), radius: 24, color: .white)
    }
    if !placeholderCleared && promptInside.isEmpty {
        // leave native
    }
    if sendCobalt || generating {
        // Crisp #2563EB focus border around dock!
        strokeRR(dock.insetBy(dx: 1.5, dy: 1.5), radius: 72, color: nsColor(0x2563EB, generating ? 0.25 : 0.65), width: 4)
    }
    if !promptInside.isEmpty {
        drawText(promptInside, x: 104, y: 2028, w: 980, size: 48, weight: .regular, color: nsColor(0x0F172A), lineSpacing: 4)
    }
    // Send button circle at (996..1104, 2178..2286)
    let scx: CGFloat = 1050, scy: CGFloat = 2232, sr: CGFloat = 54
    let circle = NSBezierPath(ovalIn: CGRect(x: scx - sr, y: scy - sr, width: sr * 2, height: sr * 2))
    if generating {
        nsColor(0x2563EB, 0.78).setFill()
        circle.fill()
        drawSpinner(cx: scx, cy: scy, r: 22, color: .white, angleDeg: angle)
    } else if sendCobalt {
        nsColor(0x2563EB).setFill()
        circle.fill()
        drawUpArrow(cx: scx, cy: scy, r: 24, color: .white)
    }
}

// 2. Active Studio Typing Base (real 02_home.png, placeholder cleared, blue focus ring + cobalt Send arrow!)
do {
    let ctx = makeCtx(Int(SRC_W), Int(SRC_H))
    ctx.draw(rawStudio, in: CGRect(x: 0, y: 0, width: SRC_W, height: SRC_H))
    drawTopLeft(ctx, w: Int(SRC_W), h: Int(SRC_H)) { _ in
        drawStudioDockActive(placeholderCleared: true, generating: false, sendCobalt: true)
    }
    saveScaledPhone(ctx.makeImage()!, "\(out)/v2_screen_studio_active.png")
}

// 3. Real StudioGeneratingBubble.swift states (steps 0, 1, 2, done!)
func makeThinkingScreen(step: Int, detail: String, skeletonAlpha: CGFloat, spinnerAngle: CGFloat, dest: String) {
    let ctx = makeCtx(Int(SRC_W), Int(SRC_H))
    ctx.draw(rawStudio, in: CGRect(x: 0, y: 0, width: SRC_W, height: SRC_H))
    drawTopLeft(ctx, w: Int(SRC_W), h: Int(SRC_H)) { _ in
        // Keep exact real 9:41 status bar (0..170), exact real "Widget Studio" header (170..330), exact real tab bar (2330..2622)!
        // Paint real iOS systemGroupedBackground (#F2F2F7) over middle chat scroll area (330..1970)
        nsColor(0xF2F2F7).setFill()
        NSBezierPath(rect: CGRect(x: 0, y: 340, width: SRC_W, height: 1628)).fill()

        // Also update dock to show empty placeholder + spinning blue send circle!
        fillRR(CGRect(x: 84, y: 2012, width: 1020, height: 140), radius: 24, color: .white)
        drawText("Describe a widget to build…", x: 104, y: 2028, w: 980, size: 46, weight: .regular, color: nsColor(0x94A3B8))
        drawStudioDockActive(placeholderCleared: false, generating: true, sendCobalt: true, angle: spinnerAngle)

        // Exact user message bubble (UnifiedStudioView line 205: #2563EB, r=18pt -> 54px, right aligned!)
        let userBubble = CGRect(x: 246, y: 400, width: 900, height: 172)
        fillRR(userBubble, radius: 52, color: nsColor(0x2563EB))
        drawText("Daily hydration ring with\n+1 and Undo", x: 290, y: 428, w: 816, size: 45, weight: .medium, color: .white, lineSpacing: 8)

        // Exact StudioGeneratingBubble.swift card (groupedCard white, subtle border, r=54px!)
        let card = CGRect(x: 60, y: 618, width: 1086, height: 676)
        // Soft card shadow
        let shadowCtx = NSGraphicsContext.current!.cgContext
        shadowCtx.saveGState()
        shadowCtx.setShadow(offset: CGSize(width: 0, height: 8), blur: 24, color: rgb(0x000000, 0.06))
        fillRR(card, radius: 52, color: .white)
        shadowCtx.restoreGState()
        strokeRR(card, radius: 52, color: nsColor(0x000000, 0.06), width: 2.5)

        // Header row: spinner + "Building your widget…" + "Widget AI" blue pill
        if step < 3 {
            drawSpinner(cx: 126, cy: 696, r: 21, color: nsColor(0x475569), angleDeg: spinnerAngle)
            drawText("Building your widget…", x: 172, y: 668, w: 620, size: 44, weight: .bold, color: nsColor(0x0F172A))
        } else {
            drawCheckCircle(cx: 126, cy: 696, r: 21, color: nsColor(0x16A34A))
            drawText("Widget ready!", x: 172, y: 668, w: 620, size: 44, weight: .bold, color: nsColor(0x0F172A))
        }
        // Widget AI pill badge
        let pill = CGRect(x: 862, y: 662, width: 238, height: 66)
        fillRR(pill, radius: 33, color: nsColor(0xDBEAFE))
        drawText("Widget AI", x: 862, y: 676, w: 238, size: 32, weight: .bold, color: nsColor(0x2563EB), align: .center)

        // Detail subtitle
        drawText(detail, x: 102, y: 744, w: 990, size: 38, weight: .regular, color: nsColor(0x64748B))

        // Exact 3 steps from StudioGeneratingBubble.swift lines 10-14!
        let stepLabels = [
            "Understanding your idea…",
            "Designing your widget…",
            "Finishing your preview…"
        ]
        for (i, label) in stepLabels.enumerated() {
            let sy: CGFloat = 834 + CGFloat(i) * 76
            let col: NSColor
            let wt: NSFont.Weight
            if i < step {
                drawCheckCircle(cx: 124, cy: sy + 24, r: 22, color: nsColor(0x16A34A))
                col = nsColor(0x16A34A); wt = .semibold
            } else if i == step {
                drawSpinner(cx: 124, cy: sy + 24, r: 20, color: nsColor(0x2563EB), angleDeg: spinnerAngle + CGFloat(i * 40))
                col = nsColor(0x2563EB); wt = .semibold
            } else {
                drawEmptyCircle(cx: 124, cy: sy + 24, r: 19, color: nsColor(0xCBD5E1))
                col = nsColor(0x94A3B8); wt = .regular
            }
            drawText(label, x: 172, y: sy, w: 900, size: 40, weight: wt, color: col)
        }

        // Pulsing rounded skeleton preview card (StudioGeneratingBubble lines 57-76!)
        let skel = CGRect(x: 102, y: 1074, width: 1002, height: 184)
        fillRR(skel, radius: 42, color: nsColor(0x64748B, skeletonAlpha))
        fillRR(CGRect(x: 138, y: 1112, width: 108, height: 108), radius: 24, color: nsColor(0x64748B, skeletonAlpha + 0.08))
        fillRR(CGRect(x: 276, y: 1126, width: 380, height: 30), radius: 12, color: nsColor(0x64748B, skeletonAlpha + 0.12))
        fillRR(CGRect(x: 276, y: 1178, width: 560, height: 24), radius: 10, color: nsColor(0x64748B, skeletonAlpha + 0.06))
    }
    saveScaledPhone(ctx.makeImage()!, dest)
}

makeThinkingScreen(step: 0, detail: "Designing with Widget AI…", skeletonAlpha: 0.09, spinnerAngle: 0, dest: "\(out)/v2_studio_think_0.png")
makeThinkingScreen(step: 1, detail: "Putting your widget together…", skeletonAlpha: 0.18, spinnerAngle: 120, dest: "\(out)/v2_studio_think_1.png")
makeThinkingScreen(step: 2, detail: "Finalizing preview…", skeletonAlpha: 0.11, spinnerAngle: 240, dest: "\(out)/v2_studio_think_2.png")
makeThinkingScreen(step: 3, detail: "Added Hydration Ring to preview", skeletonAlpha: 0.16, spinnerAngle: 330, dest: "\(out)/v2_studio_think_done.png")

// 4. Real Completed Studio Screen (UnifiedStudioView with pinned Hydration Ring widget!)
do {
    let ctx = makeCtx(Int(SRC_W), Int(SRC_H))
    ctx.draw(rawStudio, in: CGRect(x: 0, y: 0, width: SRC_W, height: SRC_H))
    drawTopLeft(ctx, w: Int(SRC_W), h: Int(SRC_H)) { ns in
        // Clear header title + middle content
        nsColor(0xF2F2F7).setFill()
        NSBezierPath(rect: CGRect(x: 0, y: 185, width: SRC_W, height: 1785)).fill()

        // Header: "Hydration Ring"
        drawText("Hydration Ring", x: 160, y: 232, w: 886, size: 52, weight: .bold, color: nsColor(0x0F172A), align: .center)

        // Pinned live preview card! (Centered real WATER 5/8 +1 widget, rounded + crisp shadow!)
        let cg = ns.cgContext
        let wc = CGRect(x: 318, y: 356, width: 570, height: 570)
        cg.saveGState()
        cg.setShadow(offset: CGSize(width: 0, height: 18), blur: 36, color: rgb(0x1D4ED8, 0.28))
        fillRR(wc, radius: 86, color: nsColor(0x1D4ED8))
        cg.restoreGState()

        cg.saveGState()
        // Remember we are inside flipped NSGraphicsContext, so unflip just to draw CGImage right-side-up!
        cg.translateBy(x: wc.minX, y: wc.maxY)
        cg.scaleBy(x: 1, y: -1)
        cg.addPath(rrect(CGRect(x: 0, y: 0, width: wc.width, height: wc.height), 86))
        cg.clip()
        cg.draw(rawWaterS, in: CGRect(x: 0, y: 0, width: wc.width, height: wc.height))
        cg.restoreGState()

        // User message bubble
        let ub = CGRect(x: 246, y: 984, width: 900, height: 158)
        fillRR(ub, radius: 50, color: nsColor(0x2563EB))
        drawText("Daily hydration ring with\n+1 and Undo", x: 290, y: 1006, w: 816, size: 42, weight: .medium, color: .white, lineSpacing: 6)

        // Assistant concise reply
        drawText("Built your Hydration Ring — tap +1\nto log a cup right on your Home Screen.", x: 74, y: 1184, w: 1040, size: 42, weight: .regular, color: nsColor(0x0F172A), lineSpacing: 8)

        // Quick tweaks chips (UnifiedStudioView lines 237-255!)
        drawText("QUICK TWEAKS", x: 74, y: 1352, w: 600, size: 32, weight: .semibold, color: nsColor(0x64748B))
        let chips = ["Larger text", "Add sparkline", "Add quick-add", "Add QR code"]
        for (i, label) in chips.enumerated() {
            let col = i % 2
            let row = i / 2
            let cr = CGRect(x: 64 + CGFloat(col) * 552, y: 1412 + CGFloat(row) * 124, width: 526, height: 102)
            fillRR(cr, radius: 30, color: .white)
            strokeRR(cr, radius: 30, color: nsColor(0x000000, 0.06), width: 2)
            drawText(label, x: cr.minX + 36, y: cr.minY + 26, w: cr.width - 72, size: 38, weight: .medium, color: nsColor(0x0F172A))
        }

        // Bottom dock placeholder updated to "Ask AI to tweak..."
        fillRR(CGRect(x: 84, y: 2012, width: 1020, height: 140), radius: 24, color: .white)
        drawText("Ask AI to tweak \"Hydration Ring\"…", x: 104, y: 2028, w: 980, size: 44, weight: .regular, color: nsColor(0x94A3B8))
    }
    saveScaledPhone(ctx.makeImage()!, "\(out)/v2_studio_result.png")
}

print("All v2 high-DPI authentic Studio assets built successfully!")
