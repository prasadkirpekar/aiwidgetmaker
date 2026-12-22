import Foundation
import CoreGraphics
import AppKit
import ImageIO
import UniformTypeIdentifiers

let caps = "/Users/prasad/Documents/Projects/AIWidgetMaker/promo/captures"
let outPhone = "/Users/prasad/Documents/Projects/AIWidgetMaker/appstore-screenshots/v1.2-iphone-67"
let outPad = "/Users/prasad/Documents/Projects/AIWidgetMaker/appstore-screenshots/v1.2-ipad-13"
try? FileManager.default.createDirectory(atPath: outPhone, withIntermediateDirectories: true)
try? FileManager.default.createDirectory(atPath: outPad, withIntermediateDirectories: true)

func loadCG(_ path: String) -> CGImage {
    CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil)!, 0, nil)!
}

func saveOpaquePNG(_ img: CGImage, _ path: String) {
    let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, img, nil)
    CGImageDestinationFinalize(dest)
}

func makeRGBCtx(_ w: Int, _ h: Int) -> CGContext {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    // Opaque RGB (noneSkipLast) — App Store Connect rejects PNGs with alpha channel!
    return CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
}

func rgb(_ hex: Int, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255.0,
            green: CGFloat((hex >> 8) & 0xff) / 255.0,
            blue: CGFloat(hex & 0xff) / 255.0,
            alpha: a)
}

func ns(_ hex: Int, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255.0,
            green: CGFloat((hex >> 8) & 0xff) / 255.0,
            blue: CGFloat(hex & 0xff) / 255.0,
            alpha: a)
}

func rrect(_ r: CGRect, _ rad: CGFloat) -> CGPath {
    CGPath(roundedRect: r, cornerWidth: rad, cornerHeight: rad, transform: nil)
}

func drawTextTop(_ ctx: CGContext, _ w: Int, _ h: Int, body: () -> Void) {
    ctx.saveGState()
    ctx.translateBy(x: 0, y: CGFloat(h))
    ctx.scaleBy(x: 1, y: -1)
    let nsg = NSGraphicsContext(cgContext: ctx, flipped: true)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = nsg
    body()
    NSGraphicsContext.restoreGraphicsState()
    ctx.restoreGState()
}

func drawStr(_ text: String, x: CGFloat, y: CGFloat, w: CGFloat, size: CGFloat, weight: NSFont.Weight, color: NSColor, kern: CGFloat = 0, lineSpacing: CGFloat = 6, align: NSTextAlignment = .center) {
    let para = NSMutableParagraphStyle()
    para.alignment = align
    para.lineSpacing = lineSpacing
    let attrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: size, weight: weight),
        .foregroundColor: color,
        .kern: kern,
        .paragraphStyle: para
    ]
    NSAttributedString(string: text, attributes: attrs).draw(with: CGRect(x: x, y: y, width: w, height: 600), options: [.usesLineFragmentOrigin, .usesFontLeading])
}

struct Slide {
    let file: String
    let src: String
    let eyebrow: String
    let title: String
    let bgTop: Int
    let bgBot: Int
    let glowHex: Int
    let glowAlpha: CGFloat
    let eyebrowHex: Int
    let titleHex: Int
    let bezelHex: Int
}

func renderPhoneSlide(_ s: Slide) {
    let W = 1290, H = 2796
    let ctx = makeRGBCtx(W, H)
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!

    // Background vertical gradient
    let grad = CGGradient(colorsSpace: cs, colors: [rgb(s.bgTop), rgb(s.bgBot)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: CGFloat(H)), end: CGPoint(x: 0, y: 0), options: [])

    // Ambient radial spotlight glow behind device
    let glow = CGGradient(colorsSpace: cs, colors: [rgb(s.glowHex, s.glowAlpha), rgb(s.glowHex, 0)] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(glow, startCenter: CGPoint(x: CGFloat(W) / 2, y: 1200), startRadius: 40, endCenter: CGPoint(x: CGFloat(W) / 2, y: 1200), endRadius: 960, options: [])

    // Text header (top-left flipped coords!)
    drawTextTop(ctx, W, H) {
        drawStr(s.eyebrow, x: 70, y: 152, w: CGFloat(W - 140), size: 32, weight: .bold, color: ns(s.eyebrowHex), kern: 5.5)
        drawStr(s.title, x: 64, y: 222, w: CGFloat(W - 128), size: 96, weight: .bold, color: ns(s.titleHex), kern: -1.8, lineSpacing: 8)
    }

    // Floating iPhone Titanium Frame + unmodified genuine v1.2 screenshot!
    let shot = loadCG("\(caps)/\(s.src)")
    let scW: CGFloat = 958
    let scH: CGFloat = scW * (CGFloat(shot.height) / CGFloat(shot.width))  // ~2083
    let bezel: CGFloat = 24
    let bodyW = scW + bezel * 2
    let bodyH = scH + bezel * 2
    let bx = (CGFloat(W) - bodyW) / 2
    let by = CGFloat(H) - 548 - bodyH  // Wait CG bottom-left! Let's place bottom cleanly peeking near bottom margin (top = ~548px from top)
    let bodyRect = CGRect(x: bx, y: by, width: bodyW, height: bodyH)
    let scRect = CGRect(x: bx + bezel, y: by + bezel, width: scW, height: scH)
    let outerR: CGFloat = 148, innerR: CGFloat = 124

    // Soft studio drop shadow
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -24), blur: 64, color: rgb(0x000000, s.titleHex == 0xFFFFFF ? 0.55 : 0.22))
    ctx.addPath(rrect(bodyRect, outerR))
    ctx.setFillColor(rgb(s.bezelHex))
    ctx.fillPath()
    ctx.restoreGState()

    // Metallic rim + dark inner bezel
    ctx.addPath(rrect(bodyRect, outerR))
    ctx.setFillColor(rgb(s.bezelHex))
    ctx.fillPath()
    ctx.addPath(rrect(bodyRect.insetBy(dx: 1.5, dy: 1.5), outerR - 1.5))
    ctx.setStrokeColor(rgb(0xFFFFFF, 0.24))
    ctx.setLineWidth(3)
    ctx.strokePath()
    ctx.addPath(rrect(bodyRect.insetBy(dx: 6, dy: 6), outerR - 6))
    ctx.setFillColor(rgb(0x08090C))
    ctx.fillPath()

    // Draw unmodified screenshot cleanly clipped inside screen radius
    ctx.saveGState()
    ctx.addPath(rrect(scRect, innerR))
    ctx.clip()
    ctx.interpolationQuality = .high
    ctx.draw(shot, in: scRect)
    ctx.restoreGState()

    // Dynamic Island pill at top of screen
    let diW: CGFloat = 266, diH: CGFloat = 74
    let diRect = CGRect(x: scRect.midX - diW / 2, y: scRect.maxY - 26 - diH, width: diW, height: diH)
    ctx.addPath(rrect(diRect, diH / 2))
    ctx.setFillColor(rgb(0x020204))
    ctx.fillPath()

    saveOpaquePNG(ctx.makeImage()!, "\(outPhone)/\(s.file)")
    print("Wrote iPhone \(s.file)")
}

let phoneSlides: [Slide] = [
    Slide(file: "01-studio.png", src: "02_home.png", eyebrow: "WIDGET STUDIO", title: "Describe any widget\nin one sentence.",
          bgTop: 0x0C1018, bgBot: 0x07090F, glowHex: 0x2563EB, glowAlpha: 0.42, eyebrowHex: 0xD9F99D, titleHex: 0xFFFFFF, bezelHex: 0x2A2E38),
    Slide(file: "02-templates.png", src: "03_templates.png", eyebrow: "142 LIVE TEMPLATES", title: "Pick a design.\nMake it yours.",
          bgTop: 0x1A52E0, bgBot: 0x0E2F8E, glowHex: 0x60A5FA, glowAlpha: 0.36, eyebrowHex: 0xD9F99D, titleHex: 0xFFFFFF, bezelHex: 0x1B2230),
    Slide(file: "03-more-templates.png", src: "03b_templates_mid.png", eyebrow: "EVERY CATEGORY", title: "Habits, countdowns,\nfinance & scores.",
          bgTop: 0xF5F7FB, bgBot: 0xE7ECF5, glowHex: 0x2563EB, glowAlpha: 0.14, eyebrowHex: 0x1D4ED8, titleHex: 0x0F172A, bezelHex: 0x2C313B),
    Slide(file: "04-customize-medium.png", src: "04b_hydration_M_5.png", eyebrow: "INTERACTIVE PREVIEW", title: "Try every tap\nbefore you add.",
          bgTop: 0x0A353D, bgBot: 0x061D24, glowHex: 0x2DD4BF, glowAlpha: 0.30, eyebrowHex: 0x99F6E4, titleHex: 0xFFFFFF, bezelHex: 0x262C35),
    Slide(file: "05-dark-mode.png", src: "04d_hydration_L_dark.png", eyebrow: "EVERY SIZE & LOOK", title: "Small, Medium, Large.\nLight & Dark.",
          bgTop: 0x0D111A, bgBot: 0x06080D, glowHex: 0xD9F99D, glowAlpha: 0.22, eyebrowHex: 0xD9F99D, titleHex: 0xFFFFFF, bezelHex: 0x323744),
    Slide(file: "06-onboarding.png", src: "01_onboarding.png", eyebrow: "LIVE ONBOARDING", title: "Ready in seconds.\nNo code. Ever.",
          bgTop: 0xEEF2FF, bgBot: 0xE0E7FF, glowHex: 0x4F46E5, glowAlpha: 0.16, eyebrowHex: 0x3730A3, titleHex: 0x0F172A, bezelHex: 0x2C313B),
    Slide(file: "07-ai-providers.png", src: "06_ai_provider.png", eyebrow: "YOUR AI, YOUR WAY", title: "Widget AI, ChatGPT,\nClaude & your key.",
          bgTop: 0x0F172A, bgBot: 0x090D18, glowHex: 0x10B981, glowAlpha: 0.26, eyebrowHex: 0x6EE7B7, titleHex: 0xFFFFFF, bezelHex: 0x2D3340),
]

for s in phoneSlides { renderPhoneSlide(s) }

// Also render iPad 13" (2064x2752) marketing frames if raw iPad captures exist!
let mode = CommandLine.arguments.contains("--ipad")
if mode {
    let ipadRaw = "/Users/prasad/Documents/Projects/AIWidgetMaker/appstore-screenshots/v1.2-ipad-raw"
    let ipadSlides: [(String, String, String, String, Int, Int, Int, CGFloat, Int, Int)] = [
        ("01-studio.png", "01-studio.png", "WIDGET STUDIO", "Describe any widget\nin one sentence.", 0x0C1018, 0x07090F, 0x2563EB, 0.36, 0xD9F99D, 0xFFFFFF),
        ("02-templates.png", "02-templates.png", "142 LIVE TEMPLATES", "Pick a design. Make it yours.", 0x1A52E0, 0x0E2F8E, 0x60A5FA, 0.30, 0xD9F99D, 0xFFFFFF),
        ("03-more-templates.png", "03-more-templates.png", "EVERY CATEGORY", "Habits, countdowns, finance & more.", 0xF5F7FB, 0xE7ECF5, 0x2563EB, 0.12, 0x1D4ED8, 0x0F172A),
        ("04-customize-dark.png", "04-customize-dark.png", "EVERY SIZE & LOOK", "Small, Medium, Large. Light & Dark.", 0x0D111A, 0x06080D, 0xD9F99D, 0.20, 0xD9F99D, 0xFFFFFF),
        ("05-onboarding.png", "05-onboarding.png", "INTERACTIVE SETUP", "Ready in seconds. No code. Ever.", 0xEEF2FF, 0xE0E7FF, 0x4F46E5, 0.14, 0x3730A3, 0x0F172A),
        ("06-ai-providers.png", "06-ai-providers.png", "YOUR AI, YOUR WAY", "Widget AI, ChatGPT, Claude & your key.", 0x0F172A, 0x090D18, 0x10B981, 0.22, 0x6EE7B7, 0xFFFFFF),
    ]
    for (outName, srcName, eye, title, bgT, bgB, gHex, gA, eyeHex, tHex) in ipadSlides {
        let p = "\(ipadRaw)/\(srcName)"
        guard FileManager.default.fileExists(atPath: p) else { print("SKIP missing iPad", srcName); continue }
        let W = 2064, H = 2752
        let ctx = makeRGBCtx(W, H)
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let grad = CGGradient(colorsSpace: cs, colors: [rgb(bgT), rgb(bgB)] as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: CGFloat(H)), end: CGPoint(x: 0, y: 0), options: [])
        let glow = CGGradient(colorsSpace: cs, colors: [rgb(gHex, gA), rgb(gHex, 0)] as CFArray, locations: [0, 1])!
        ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 1032, y: 1150), startRadius: 60, endCenter: CGPoint(x: 1032, y: 1150), endRadius: 1200, options: [])
        drawTextTop(ctx, W, H) {
            drawStr(eye, x: 100, y: 118, w: CGFloat(W - 200), size: 36, weight: .bold, color: ns(eyeHex), kern: 6)
            drawStr(title, x: 90, y: 186, w: CGFloat(W - 180), size: 96, weight: .bold, color: ns(tHex), kern: -1.8, lineSpacing: 8)
        }
        let shot = loadCG(p)
        let scW: CGFloat = 1600
        let scH: CGFloat = scW * (CGFloat(shot.height) / CGFloat(shot.width))
        let bezel: CGFloat = 30
        let bodyRect = CGRect(x: (CGFloat(W) - scW - bezel * 2) / 2, y: CGFloat(H) - 455 - (scH + bezel * 2), width: scW + bezel * 2, height: scH + bezel * 2)
        let scRect = bodyRect.insetBy(dx: bezel, dy: bezel)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -20), blur: 60, color: rgb(0x000000, tHex == 0xFFFFFF ? 0.55 : 0.22))
        ctx.addPath(rrect(bodyRect, 72)); ctx.setFillColor(rgb(0x1C1F26)); ctx.fillPath()
        ctx.restoreGState()
        ctx.addPath(rrect(bodyRect.insetBy(dx: 1.5, dy: 1.5), 70.5)); ctx.setStrokeColor(rgb(0xFFFFFF, 0.22)); ctx.setLineWidth(3); ctx.strokePath()
        ctx.saveGState()
        ctx.addPath(rrect(scRect, 48)); ctx.clip()
        ctx.interpolationQuality = .high
        ctx.draw(shot, in: scRect)
        ctx.restoreGState()
        saveOpaquePNG(ctx.makeImage()!, "\(outPad)/\(outName)")
        print("Wrote iPad \(outName)")
    }
}
