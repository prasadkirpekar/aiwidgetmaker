import Foundation
import ImageIO
import UIKit
@preconcurrency import MapKit
import CoreImage
import CoreImage.CIFilterBuiltins

/// Pre-fetches remote HTTPS images and static MapKit snapshots into App Group storage,
/// downsampled for WidgetKit (<30 MB RAM), and generates on-device QR codes via CoreImage.
public enum WidgetMediaCache {
    private static let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    public static func imageCacheKey(urlString: String) -> String {
        AppGroupStore.mediaCacheKey(for: "img:" + urlString)
    }

    public static func mapCacheKey(latitude: Double, longitude: Double, dark: Bool) -> String {
        let latStr = String(format: "%.3f", latitude)
        let lonStr = String(format: "%.3f", longitude)
        return AppGroupStore.mediaCacheKey(for: "map:\(latStr),\(lonStr):\(dark ? "d" : "l")")
    }

    public static func downsampleImage(data: Data, maxPixelSize: Int = 360) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        let uiImage = UIImage(cgImage: cgImage)
        let alpha = cgImage.alphaInfo
        let hasAlpha = alpha == .premultipliedFirst || alpha == .premultipliedLast || alpha == .first || alpha == .last
        return hasAlpha ? uiImage.pngData() : uiImage.jpegData(compressionQuality: 0.82)
    }

    @discardableResult
    public static func fetchAndCacheImage(
        urlString: String,
        session: URLSession = .shared,
        store: AppGroupStore = .shared,
        timeout: TimeInterval = 7
    ) async -> Bool {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.lowercased().hasPrefix("https://"),
              let components = URLComponents(string: trimmed),
              components.scheme?.lowercased() == "https",
              !(components.host ?? "").isEmpty,
              let url = components.url else {
            return false
        }
        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.setValue("image/*,*/*;q=0.8", forHTTPHeaderField: "Accept")
        guard let (data, response) = try? await session.data(for: request),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              !data.isEmpty,
              data.count <= 8_000_000,
              let downsampled = downsampleImage(data: data, maxPixelSize: 360) else {
            return false
        }
        store.saveImageData(downsampled, forKey: imageCacheKey(urlString: trimmed))
        return true
    }

    @discardableResult
    public static func renderAndCacheMapSnapshot(
        latitude: Double,
        longitude: Double,
        dark: Bool,
        store: AppGroupStore = .shared
    ) async -> Bool {
        guard (-90...90).contains(latitude), (-180...180).contains(longitude) else { return false }
        let coord = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        let options = MKMapSnapshotter.Options()
        options.region = MKCoordinateRegion(
            center: coord,
            span: MKCoordinateSpan(latitudeDelta: 0.015, longitudeDelta: 0.015)
        )
        options.size = CGSize(width: 260, height: 140)
        options.scale = 2.0
        options.traitCollection = UITraitCollection(userInterfaceStyle: dark ? .dark : .light)

        let snapshotter = MKMapSnapshotter(options: options)
        guard let snapshot = try? await snapshotter.start() else { return false }

        let format = UIGraphicsImageRendererFormat()
        format.scale = options.scale
        let rendered = UIGraphicsImageRenderer(size: options.size, format: format).image { ctx in
            snapshot.image.draw(at: .zero)
            let pt = snapshot.point(for: coord)
            let ringRect = CGRect(x: pt.x - 9, y: pt.y - 9, width: 18, height: 18)
            ctx.cgContext.setFillColor(UIColor.white.cgColor)
            ctx.cgContext.fillEllipse(in: ringRect)
            let pinRect = CGRect(x: pt.x - 6, y: pt.y - 6, width: 12, height: 12)
            ctx.cgContext.setFillColor(UIColor.systemBlue.cgColor)
            ctx.cgContext.fillEllipse(in: pinRect)
        }
        guard let jpeg = rendered.jpegData(compressionQuality: 0.85) else { return false }
        store.saveImageData(jpeg, forKey: mapCacheKey(latitude: latitude, longitude: longitude, dark: dark))
        return true
    }

    @discardableResult
    public static func prefetchMedia(
        for spec: WidgetSpec,
        state: WidgetState,
        session: URLSession = .shared,
        store: AppGroupStore = .shared,
        isWidgetExtension: Bool
    ) async -> Bool {
        let derived = WidgetRuntime.evaluateDerived(spec: spec, values: state.values)
        let stateTypes = spec.stateTypesMap
        var merged = state.values
        for (k, v) in derived { merged[k] = v }

        var imageURLs: [String] = []
        var mapCoords: [(Double, Double)] = []
        for slot in spec.layout.slots.allNodes {
            collectMediaTargets(
                in: slot.node,
                values: state.values,
                derived: derived,
                merged: merged,
                stateTypes: stateTypes,
                imageURLs: &imageURLs,
                mapCoords: &mapCoords
            )
        }

        var anyUpdated = false
        for url in imageURLs.prefix(4) {
            let key = imageCacheKey(urlString: url)
            if isWidgetExtension && store.hasImageData(forKey: key) { continue }
            if await fetchAndCacheImage(urlString: url, session: session, store: store, timeout: isWidgetExtension ? 6 : 8) {
                anyUpdated = true
            }
        }
        for (lat, lon) in mapCoords.prefix(2) {
            for dark in [false, true] {
                let key = mapCacheKey(latitude: lat, longitude: lon, dark: dark)
                if store.hasImageData(forKey: key) { continue }
                if await renderAndCacheMapSnapshot(latitude: lat, longitude: lon, dark: dark, store: store) {
                    anyUpdated = true
                }
            }
        }
        return anyUpdated
    }

    public static func generateQRCodeImage(from content: String) -> UIImage? {
        guard !content.isEmpty else { return nil }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(content.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        guard let cg = ciContext.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cg)
    }

    private static func resolveCoord(_ coord: CoordOperand, merged: [String: StateValue]) -> Double? {
        switch coord {
        case .literal(let d): return d
        case .ref(let key):
            if case .number(let n) = merged[key] { return n }
            return nil
        }
    }

    private static func collectMediaTargets(
        in node: WidgetNode,
        values: [String: StateValue],
        derived: [String: StateValue],
        merged: [String: StateValue],
        stateTypes: [String: String],
        imageURLs: inout [String],
        mapCoords: inout [(Double, Double)]
    ) {
        switch node.kind {
        case .image(let url, _, _, _, _, _, _, _):
            let resolved = WidgetRuntime.interpolate(url, values: values, derived: derived, stateTypes: stateTypes)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if resolved.lowercased().hasPrefix("https://"), !imageURLs.contains(resolved) {
                imageURLs.append(resolved)
            }
        case .mapSnapshot(let lat, let lon, _, _, _, _):
            if let rLat = resolveCoord(lat, merged: merged),
               let rLon = resolveCoord(lon, merged: merged),
               !mapCoords.contains(where: { abs($0.0 - rLat) < 0.0005 && abs($0.1 - rLon) < 0.0005 }) {
                mapCoords.append((rLat, rLon))
            }
        default:
            break
        }
        for child in node.children {
            collectMediaTargets(
                in: child,
                values: values,
                derived: derived,
                merged: merged,
                stateTypes: stateTypes,
                imageURLs: &imageURLs,
                mapCoords: &mapCoords
            )
        }
    }
}
