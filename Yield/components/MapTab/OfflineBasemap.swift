import SwiftUI
import MapKit
import UIKit
import ImageIO

struct OfflineBasemap: View {
    let map: Projection

    @Environment(\.displayScale) var displayScale

    private struct Layer {
        let image: UIImage
        let rect: CGRect
        var clip: CGRect? = nil
        var opacity = 1.0
    }

    var body: some View {
        let _ = TileStore.shared.revision
        let layers = satelliteLayers() + habitatLayers()
        Canvas {
            context, size in
            
            context.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .color(Color(red: 0.87, green: 0.91, blue: 0.93))
            )

            for layer in layers {
                var layerContext = context
                layerContext.opacity = layer.opacity
                if let clip = layer.clip {
                    layerContext.clip(to: Path(clip))
                }
                layerContext.draw(
                    Image(uiImage: layer.image),
                    in: layer.rect
                )
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: - Satellite tiles

    @MainActor
    private func satelliteLayers() -> [Layer] {
        let store = TileStore.shared
        let world = MKMapRect.world
        let baseZoom = 2
        let tileScreenWidth = world.width * map.scale / 256.0

        let zoom = min(
            6,
            max(baseZoom, Int(floor(log2(max(tileScreenWidth, 1.0)))))
        )

        for x in 0..<(1 << baseZoom) {
            for y in 0..<(1 << baseZoom) {
                _ = store.image(.satellite(
                    zoom: baseZoom,
                    x: x,
                    y: y,
                    pinned: true
                ))
            }
        }

        let count = 1 << zoom
        let tileMapSize = world.width / Double(count)

        let halfWidth = Double(map.size.width) / (2 * map.scale)
        let halfHeight = Double(map.size.height) / (2 * map.scale)

        let minX = Int(floor((map.center.x - halfWidth - world.minX) / tileMapSize))
        let maxX = Int(floor((map.center.x + halfWidth - world.minX) / tileMapSize))
        let minY = max(0, Int(floor((map.center.y - halfHeight - world.minY) / tileMapSize)))
        let maxY = min(
            count - 1,
            Int(floor((map.center.y + halfHeight - world.minY) / tileMapSize))
        )

        guard minX <= maxX, minY <= maxY else {
            return []
        }

        func tileRect(zoom: Int, x: Int, y: Int) -> CGRect {
            let side = world.width / Double(1 << zoom)
            let x0 = world.minX + Double(x) * side
            let y0 = world.minY + Double(y) * side
            return screenRect(
                x0: x0,
                y0: y0,
                x1: x0 + side,
                y1: y0 + side
            )
        }

        var layers: [Layer] = []

        for y in minY...maxY {
            for x in minX...maxX {
                let rect = tileRect(zoom: zoom, x: x, y: y)
                let column = (x % count + count) % count

                if let image = store.image(.satellite(
                    zoom: zoom,
                    x: column,
                    y: y,
                    pinned: zoom == baseZoom
                )) {
                    layers.append(Layer(image: image, rect: rect))
                    continue
                }

                for parent in stride(
                    from: zoom - 1,
                    through: baseZoom,
                    by: -1
                ) {
                    let px = x >> (zoom - parent)
                    let py = y >> (zoom - parent)
                    let request = TileRequest.satellite(
                        zoom: parent,
                        x: column >> (zoom - parent),
                        y: py,
                        pinned: parent == baseZoom
                    )

                    if let image = store.cached(request) {
                        layers.append(Layer(
                            image: image,
                            rect: tileRect(zoom: parent, x: px, y: py),
                            clip: rect
                        ))
                        break
                    }
                }
            }
        }

        return layers
    }

    // MARK: - Habitat tiles

    @MainActor
    private func habitatLayers() -> [Layer] {
        let store = TileStore.shared
        let world = MKMapRect.world
        let viewport = CGRect(origin: .zero, size: map.size)

        let tileScreenWidth =
            world.width * (1024.0 / 7200.0) * map.scale

        let overview = store.image(.habitatOverview)
        let worldRect = screenRect(
            x0: world.minX,
            y0: world.minY,
            x1: world.maxX,
            y1: world.maxY
        )
        let shifts = (-1...1).map { CGFloat($0) * map.worldWidth }

        if tileScreenWidth < 140 {
            guard let overview else {
                return []
            }

            return shifts
                .map { worldRect.offsetBy(dx: $0, dy: 0) }
                .filter { $0.intersects(viewport) }
                .map { Layer(image: overview, rect: $0, opacity: 0.12) }
        }

        let imageSize = 7200
        let tileSize = 1024
        var visible: [(name: String, rect: CGRect, worldRect: CGRect)] = []

        for row in 0..<8 {
            for column in 0..<8 {
                let pixelX0 = column * tileSize
                let pixelY0 = row * tileSize

                let pixelX1 = min(pixelX0 + tileSize, imageSize)
                let pixelY1 = min(pixelY0 + tileSize, imageSize)

                let rect = screenRect(
                    x0: world.minX + Double(pixelX0) / Double(imageSize) * world.width,
                    y0: world.minY + Double(pixelY0) / Double(imageSize) * world.height,
                    x1: world.minX + Double(pixelX1) / Double(imageSize) * world.width,
                    y1: world.minY + Double(pixelY1) / Double(imageSize) * world.height
                )

                for shift in shifts {
                    let shifted = rect.offsetBy(dx: shift, dy: 0)
                    if shifted.intersects(viewport) {
                        visible.append((
                            name: "\(column)_\(row)",
                            rect: shifted,
                            worldRect: worldRect.offsetBy(dx: shift, dy: 0)
                        ))
                    }
                }
            }
        }

        let sizes = [256, 512, 1024]
        let neededPixels = Double(tileScreenWidth * displayScale)
        var pixels = sizes.first { Double($0) >= neededPixels } ?? 1024

        while pixels > 256 && visible.count * pixels * pixels * 4 > 48 * 1024 * 1024 {
            pixels /= 2
        }

        var layers: [Layer] = []

        for tile in visible {
            if let image = store.image(.habitat(tile.name, pixels: pixels)) {
                layers.append(Layer(
                    image: image,
                    rect: tile.rect,
                    opacity: 0.22
                ))
            } else if let image = sizes.reversed().lazy
                .compactMap({ store.cached(.habitat(tile.name, pixels: $0)) })
                .first {
                layers.append(Layer(
                    image: image,
                    rect: tile.rect,
                    opacity: 0.22
                ))
            } else if let overview {
                layers.append(Layer(
                    image: overview,
                    rect: tile.worldRect,
                    clip: tile.rect,
                    opacity: 0.22
                ))
            }
        }

        return layers
    }

    // MARK: - Coordinates

    private func screenRect(
        x0: Double,
        y0: Double,
        x1: Double,
        y1: Double
    ) -> CGRect {
        CGRect(
            x: map.size.width / 2 +
                CGFloat((x0 - map.center.x) * map.scale),
            y: map.size.height / 2 +
                CGFloat((y0 - map.center.y) * map.scale),
            width: CGFloat((x1 - x0) * map.scale),
            height: CGFloat((y1 - y0) * map.scale)
        )
    }
}

// MARK: - Tile loading

private struct TileRequest {
    enum Storage {
        case satellite, habitat, pinned
    }

    let key: String
    let url: URL?
    let maxPixels: Int?
    let storage: Storage

    static func satellite(
        zoom: Int,
        x: Int,
        y: Int,
        pinned: Bool
    ) -> TileRequest {
        TileRequest(
            key: "satellite/\(zoom)/\(x)/\(y)",
            url: Bundle.main.url(forResource: "Satellite", withExtension: nil)?
                .appendingPathComponent("tiles/\(zoom)/\(x)/\(y).jpg"),
            maxPixels: nil,
            storage: pinned ? .pinned : .satellite
        )
    }

    static func habitat(_ name: String, pixels: Int) -> TileRequest {
        TileRequest(
            key: "habitat/\(name)@\(pixels)",
            url: Bundle.main.url(forResource: name, withExtension: "png"),
            maxPixels: pixels,
            storage: .habitat
        )
    }

    static var habitatOverview: TileRequest {
        TileRequest(
            key: "habitat/overview",
            url: Bundle.main.url(forResource: "MCD12C1_2025_overview", withExtension: "png"),
            maxPixels: 2048,
            storage: .pinned
        )
    }
}

@MainActor
@Observable
private final class TileStore {
    static let shared = TileStore()

    private(set) var revision = 0

    @ObservationIgnored private var pinned: [String: UIImage] = [:]
    @ObservationIgnored private var loading: Set<String> = []
    @ObservationIgnored private var failed: Set<String> = []
    @ObservationIgnored private let satellite = TileStore.makeCache()
    @ObservationIgnored private let habitat = TileStore.makeCache()

    private static func makeCache() -> NSCache<NSString, UIImage> {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 64 * 1024 * 1024
        return cache
    }

    func cached(_ request: TileRequest) -> UIImage? {
        switch request.storage {
        case .pinned: return pinned[request.key]
        case .satellite: return satellite.object(forKey: request.key as NSString)
        case .habitat: return habitat.object(forKey: request.key as NSString)
        }
    }

    func image(_ request: TileRequest) -> UIImage? {
        if let image = cached(request) {
            return image
        }

        let key = request.key
        guard !loading.contains(key), !failed.contains(key) else {
            return nil
        }

        guard let url = request.url else {
            print("Missing map image: \(key)")
            failed.insert(key)
            return nil
        }

        loading.insert(key)
        let maxPixels = request.maxPixels

        Task {
            let image = await Task.detached(priority: .userInitiated) {
                TileStore.decode(url, maxPixels: maxPixels)
            }.value

            finish(request, image: image)
        }

        return nil
    }

    private func finish(_ request: TileRequest, image: UIImage?) {
        loading.remove(request.key)

        guard let image else {
            print("Could not load map image: \(request.key)")
            failed.insert(request.key)
            return
        }

        let cost = image.cgImage.map { $0.bytesPerRow * $0.height } ?? 0
        let key = request.key as NSString

        switch request.storage {
        case .pinned: pinned[request.key] = image
        case .satellite: satellite.setObject(image, forKey: key, cost: cost)
        case .habitat: habitat.setObject(image, forKey: key, cost: cost)
        }

        revision += 1
    }

    nonisolated private static func decode(_ url: URL, maxPixels: Int?) -> UIImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            return nil
        }

        var options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true
        ]
        if let maxPixels {
            options[kCGImageSourceThumbnailMaxPixelSize] = maxPixels
        }

        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
            .map { UIImage(cgImage: $0) }
    }
}
