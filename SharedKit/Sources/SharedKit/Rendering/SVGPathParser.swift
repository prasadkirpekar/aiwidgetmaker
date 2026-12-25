import SwiftUI

/// Pure-Swift deterministic parser for safe SVG path `d` commands
/// (`M/m, L/l, H/h, V/v, C/c, S/s, Q/q, T/t, Z/z`), scaled into a target `CGRect`
/// from a declared `viewBox: [width, height]`.
public struct SVGVectorShape: Shape {
    public var d: String
    public var viewBoxWidth: CGFloat
    public var viewBoxHeight: CGFloat

    public init(d: String, viewBoxWidth: CGFloat, viewBoxHeight: CGFloat) {
        self.d = d
        self.viewBoxWidth = max(1, viewBoxWidth)
        self.viewBoxHeight = max(1, viewBoxHeight)
    }

    public func path(in rect: CGRect) -> Path {
        let raw = SVGPathParser.parse(d)
        let sx = rect.width / viewBoxWidth
        let sy = rect.height / viewBoxHeight
        let transform = CGAffineTransform(translationX: rect.minX, y: rect.minY)
            .scaledBy(x: sx, y: sy)
        return raw.applying(transform)
    }
}

public enum SVGPathParser {
    private enum Token {
        case command(Character)
        case number(CGFloat)
    }

    private static let tokenRegex = try! NSRegularExpression(
        pattern: #"([MmLlHhVvCcSsQqTtZz])|([+-]?(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?)"#
    )

    public static func parse(_ d: String) -> Path {
        var path = Path()
        let tokens = tokenize(d)
        guard !tokens.isEmpty else { return path }

        var idx = 0
        var current = CGPoint.zero
        var subpathStart = CGPoint.zero
        var lastCubicControl: CGPoint?
        var lastQuadControl: CGPoint?
        var activeCmd: Character?

        func nextNumber() -> CGFloat? {
            guard idx < tokens.count, case .number(let v) = tokens[idx] else { return nil }
            idx += 1
            return v
        }

        while idx < tokens.count {
            if case .command(let cmd) = tokens[idx] {
                activeCmd = cmd
                idx += 1
            } else if activeCmd == nil {
                idx += 1
                continue
            }

            guard let cmd = activeCmd else { break }

            switch cmd {
            case "M", "m":
                guard let x = nextNumber(), let y = nextNumber() else { break }
                let pt = cmd == "m" ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                path.move(to: pt)
                current = pt
                subpathStart = pt
                lastCubicControl = nil
                lastQuadControl = nil
                // Subsequent coordinate pairs after M/m are treated as implicit L/l
                activeCmd = (cmd == "m") ? "l" : "L"

            case "L", "l":
                guard let x = nextNumber(), let y = nextNumber() else { break }
                let pt = cmd == "l" ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                path.addLine(to: pt)
                current = pt
                lastCubicControl = nil
                lastQuadControl = nil

            case "H", "h":
                guard let x = nextNumber() else { break }
                let pt = CGPoint(x: cmd == "h" ? current.x + x : x, y: current.y)
                path.addLine(to: pt)
                current = pt
                lastCubicControl = nil
                lastQuadControl = nil

            case "V", "v":
                guard let y = nextNumber() else { break }
                let pt = CGPoint(x: current.x, y: cmd == "v" ? current.y + y : y)
                path.addLine(to: pt)
                current = pt
                lastCubicControl = nil
                lastQuadControl = nil

            case "C", "c":
                guard let x1 = nextNumber(), let y1 = nextNumber(),
                      let x2 = nextNumber(), let y2 = nextNumber(),
                      let x = nextNumber(), let y = nextNumber() else { break }
                let rel = cmd == "c"
                let c1 = CGPoint(x: rel ? current.x + x1 : x1, y: rel ? current.y + y1 : y1)
                let c2 = CGPoint(x: rel ? current.x + x2 : x2, y: rel ? current.y + y2 : y2)
                let end = CGPoint(x: rel ? current.x + x : x, y: rel ? current.y + y : y)
                path.addCurve(to: end, control1: c1, control2: c2)
                current = end
                lastCubicControl = c2
                lastQuadControl = nil

            case "S", "s":
                guard let x2 = nextNumber(), let y2 = nextNumber(),
                      let x = nextNumber(), let y = nextNumber() else { break }
                let rel = cmd == "s"
                let c1: CGPoint = {
                    if let prev = lastCubicControl {
                        return CGPoint(x: 2 * current.x - prev.x, y: 2 * current.y - prev.y)
                    }
                    return current
                }()
                let c2 = CGPoint(x: rel ? current.x + x2 : x2, y: rel ? current.y + y2 : y2)
                let end = CGPoint(x: rel ? current.x + x : x, y: rel ? current.y + y : y)
                path.addCurve(to: end, control1: c1, control2: c2)
                current = end
                lastCubicControl = c2
                lastQuadControl = nil

            case "Q", "q":
                guard let x1 = nextNumber(), let y1 = nextNumber(),
                      let x = nextNumber(), let y = nextNumber() else { break }
                let rel = cmd == "q"
                let c1 = CGPoint(x: rel ? current.x + x1 : x1, y: rel ? current.y + y1 : y1)
                let end = CGPoint(x: rel ? current.x + x : x, y: rel ? current.y + y : y)
                path.addQuadCurve(to: end, control: c1)
                current = end
                lastQuadControl = c1
                lastCubicControl = nil

            case "T", "t":
                guard let x = nextNumber(), let y = nextNumber() else { break }
                let rel = cmd == "t"
                let c1: CGPoint = {
                    if let prev = lastQuadControl {
                        return CGPoint(x: 2 * current.x - prev.x, y: 2 * current.y - prev.y)
                    }
                    return current
                }()
                let end = CGPoint(x: rel ? current.x + x : x, y: rel ? current.y + y : y)
                path.addQuadCurve(to: end, control: c1)
                current = end
                lastQuadControl = c1
                lastCubicControl = nil

            case "Z", "z":
                path.closeSubpath()
                current = subpathStart
                lastCubicControl = nil
                lastQuadControl = nil
                activeCmd = nil

            default:
                activeCmd = nil
            }
        }

        return path
    }

    private static func tokenize(_ d: String) -> [Token] {
        let ns = d as NSString
        let matches = tokenRegex.matches(in: d, options: [], range: NSRange(location: 0, length: ns.length))
        var out: [Token] = []
        out.reserveCapacity(matches.count)
        for m in matches {
            if m.range(at: 1).location != NSNotFound,
               let ch = ns.substring(with: m.range(at: 1)).first {
                out.append(.command(ch))
            } else if m.range(at: 2).location != NSNotFound,
                      let val = Double(ns.substring(with: m.range(at: 2))),
                      val.isFinite {
                out.append(.number(CGFloat(val)))
            }
        }
        return out
    }
}
