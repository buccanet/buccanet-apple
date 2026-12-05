import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI

/// The modules of a QR code, without its quiet zone, one cell each.
struct QRMatrix: Equatable {
    let size: Int
    let dark: [Bool]

    subscript(x: Int, y: Int) -> Bool { dark[y * size + x] }

    /// Encodes `text` on this device with CoreImage. A contact link carries a whole person card,
    /// about 1.3 KB, so the lowest error correction keeps the code at the fewest modules a camera
    /// has to resolve.
    static func encode(_ text: String) -> QRMatrix? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "L"
        guard let image = filter.outputImage else { return nil }
        let extent = image.extent.integral
        let width = Int(extent.width), height = Int(extent.height)
        var pixels = [UInt8](repeating: 255, count: width * height)
        CIContext(options: [.workingColorSpace: NSNull()]).render(
            image, toBitmap: &pixels, rowBytes: width, bounds: extent, format: .L8, colorSpace: CGColorSpaceCreateDeviceGray()
        )
        return trimmed(pixels.map { $0 < 128 }, width: width, height: height)
    }

    /// The square of dark modules inside the margin CoreImage leaves around the code.
    private static func trimmed(_ dark: [Bool], width: Int, height: Int) -> QRMatrix? {
        let cells = (0..<height).flatMap { y in (0..<width).map { x in (x, y) } }.filter { dark[$0.1 * width + $0.0] }
        guard let minX = cells.map(\.0).min(), let minY = cells.map(\.1).min(),
              let maxX = cells.map(\.0).max() else { return nil }
        let size = maxX - minX + 1
        guard minY + size <= height else { return nil }
        let modules = (0..<size).flatMap { y in (0..<size).map { x in dark[(minY + y) * width + minX + x] } }
        return QRMatrix(size: size, dark: modules)
    }
}

/// The 4 module quiet zone the QR standard asks around a code.
private let quietZone = 4

/// A QR code drawn module for module in the preset's code colours. Each module covers a whole
/// number of screen pixels, so the code stays sharp at any size.
struct QRCodeView: View {
    @Environment(\.theme) private var theme
    @Environment(\.displayScale) private var scale
    let matrix: QRMatrix

    var body: some View {
        let colors = theme.palette.code
        Canvas { context, size in
            let cells = matrix.size + 2 * quietZone
            let module = (min(size.width, size.height) * scale / CGFloat(cells)).rounded(.down) / scale
            let side = module * CGFloat(matrix.size)
            let origin = CGPoint(
                x: ((size.width - side) / 2 * scale).rounded() / scale,
                y: ((size.height - side) / 2 * scale).rounded() / scale
            )
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(colors.fill))
            context.fill(path(module: module, origin: origin), with: .color(colors.ink))
        }
        .aspectRatio(1, contentMode: .fit)
    }

    /// Every dark module in one path, so neighbours meet without a seam.
    private func path(module: CGFloat, origin: CGPoint) -> Path {
        var path = Path()
        for y in 0..<matrix.size {
            for x in 0..<matrix.size where matrix[x, y] {
                path.addRect(CGRect(x: origin.x + CGFloat(x) * module, y: origin.y + CGFloat(y) * module, width: module, height: module))
            }
        }
        return path
    }
}
