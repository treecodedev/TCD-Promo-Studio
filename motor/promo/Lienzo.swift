import AppKit
import AVFoundation
import CoreText

// MARK: - Animación

func clamp(_ x: Double) -> Double { min(max(x, 0), 1) }
func easeOut(_ x: Double) -> Double { 1 - pow(1 - clamp(x), 3) }
func easeInOut(_ x: Double) -> Double { let c = clamp(x); return c < 0.5 ? 4 * c * c * c : 1 - pow(-2 * c + 2, 3) / 2 }
func easeBack(_ x: Double) -> Double { let c = clamp(x), k = 1.70158; return 1 + (k + 1) * pow(c - 1, 3) + k * pow(c - 1, 2) }
func lerp(_ a: Double, _ b: Double, _ p: Double) -> Double { a + (b - a) * p }

func color(_ hex: String, _ alpha: CGFloat = 1) -> CGColor {
    let v = UInt32(hex.trimmingCharacters(in: CharacterSet(charactersIn: "#")), radix: 16) ?? 0
    return CGColor(red: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255, blue: CGFloat(v & 0xFF) / 255, alpha: alpha)
}

func cargarImagen(_ url: URL) -> CGImage {
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil), let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
        fatalError("No se pudo leer la imagen \(url.path)")
    }
    return img
}

/// Una toma: video (cuadro por segundo pedido) o imagen fija.
final class Toma {
    private let generador: AVAssetImageGenerator?
    private var ultima: CGImage?

    init(_ url: URL) {
        guard FileManager.default.fileExists(atPath: url.path) else { fatalError("Falta la toma \(url.path)") }
        if ["png", "jpg", "jpeg"].contains(url.pathExtension.lowercased()) {
            generador = nil
            ultima = cargarImagen(url)
        } else {
            let g = AVAssetImageGenerator(asset: AVURLAsset(url: url))
            g.appliesPreferredTrackTransform = true
            g.requestedTimeToleranceBefore = CMTime(value: 1, timescale: 60)
            g.requestedTimeToleranceAfter = CMTime(value: 1, timescale: 60)
            generador = g
        }
    }

    func cuadro(_ segundo: Double) -> CGImage {
        if let g = generador, let img = try? g.copyCGImage(at: CMTime(seconds: max(segundo, 0), preferredTimescale: 600), actualTime: nil) {
            ultima = img
        }
        guard let img = ultima else { fatalError("La toma no tiene cuadros en el segundo \(segundo)") }
        return img
    }
}

// MARK: - Lienzo

/// Contexto de dibujo con origen arriba a la izquierda, la marca y el formato.
final class Lienzo {
    let ctx: CGContext
    let W: Double, H: Double
    let vertical: Bool
    let primario, tinta, gris, fondoColor: CGColor
    let blanco = CGColor(red: 1, green: 1, blue: 1, alpha: 1)
    private let primarioHex: String
    private let fuente: CTFontDescriptor?
    private static var fuentes: [String: CTFont] = [:]  // compartida entre cuadros

    init(ctx: CGContext, formato: Formato, marca: Marca, fuente: CTFontDescriptor?) {
        self.ctx = ctx
        W = formato.tamano.width
        H = formato.tamano.height
        vertical = formato == .vertical
        primarioHex = marca.colores.primario
        primario = color(marca.colores.primario)
        tinta = color(marca.colores.tinta)
        gris = color(marca.colores.gris)
        fondoColor = color(marca.colores.fondo)
        self.fuente = fuente
    }

    func font(_ size: CGFloat, _ weight: CGFloat) -> CTFont {
        let key = "\(Int(size * 10))-\(Int(weight))"
        if let f = Lienzo.fuentes[key] { return f }
        let f: CTFont
        if let d = fuente {
            f = CTFontCreateWithFontDescriptor(CTFontDescriptorCreateCopyWithVariation(d, 0x7767_6874 as CFNumber, weight), size, nil)
        } else {
            f = NSFont.systemFont(ofSize: size, weight: weight >= 750 ? .heavy : weight >= 600 ? .semibold : .medium) as CTFont
        }
        Lienzo.fuentes[key] = f
        return f
    }

    // MARK: Fondo e imágenes

    func fondo(_ c: CGColor? = nil, brillo: Bool = true) {
        ctx.setFillColor(c ?? fondoColor)
        ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
        guard brillo else { return }
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [color(primarioHex, 0.10), color(primarioHex, 0)] as CFArray, locations: [0, 1])!
        for (x, y, r) in [(0.85, 0.15, 0.47), (0.10, 0.90, 0.42)] {
            let c = CGPoint(x: W * x, y: H * y), radio = max(W, H) * r
            ctx.drawRadialGradient(g, startCenter: c, startRadius: 0, endCenter: c, endRadius: radio, options: [])
        }
    }

    func imagen(_ img: CGImage, _ r: CGRect) {
        ctx.saveGState()
        ctx.translateBy(x: r.minX, y: r.maxY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: r.width, height: r.height))
        ctx.restoreGState()
    }

    // MARK: Texto

    /// Divide "Cada *cinta.*" en tramos; lo que va entre asteriscos usa el color primario.
    func tramos(_ s: String, base: CGColor) -> [(String, CGColor)] {
        s.components(separatedBy: "*").enumerated().compactMap { i, t in t.isEmpty ? nil : (t, i % 2 == 1 ? primario : base) }
    }

    func linea(_ parts: [(String, CGColor)], size: CGFloat, weight: CGFloat = 800, cx: Double? = nil,
               baseline: Double, alpha: Double = 1, dy: Double = 0) {
        guard alpha > 0.001, size > 0.5 else { return }
        let s = NSMutableAttributedString()
        for (text, c) in parts {
            s.append(NSAttributedString(string: text, attributes: [
                kCTFontAttributeName as NSAttributedString.Key: font(size, weight),
                kCTForegroundColorAttributeName as NSAttributedString.Key: c,
                kCTKernAttributeName as NSAttributedString.Key: -size * 0.03,
            ]))
        }
        let line = CTLineCreateWithAttributedString(s)
        let ancho = CTLineGetTypographicBounds(line, nil, nil, nil)
        ctx.saveGState()
        ctx.setAlpha(alpha)
        ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        ctx.textPosition = CGPoint(x: (cx ?? W / 2) - ancho / 2, y: baseline + dy)
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }

    /// Titular que entra línea por línea. Vertical: arriba, fuera de la zona de botones de TikTok. Horizontal: columna izquierda.
    func titular(_ lineas: [String], t: Double) {
        let size: CGFloat = (lineas.count > 1 ? 104 : 120) * (vertical ? 1 : 1.3)
        let alto = Double(size) * 1.12
        let cx = vertical ? W / 2 : W * 0.30
        let primera = vertical ? 380 : H / 2 - Double(lineas.count - 1) * alto / 2 + Double(size) * 0.35
        for (i, texto) in lineas.enumerated() {
            let p = easeOut((t - Double(i) * 0.14) / 0.35)
            linea(tramos(texto, base: tinta), size: size, cx: cx, baseline: primera + Double(i) * alto, alpha: p, dy: (1 - p) * 50)
        }
    }

    // MARK: Teléfono

    /// Centro y escala base del teléfono según el formato.
    var telefonoBase: (cx: Double, cy: Double, escala: Double) {
        vertical ? (W / 2, 1210, 1) : (W * 0.68, H / 2 + 10, 0.72)
    }

    /// Teléfono con la pantalla `img` (alto de pantalla 1200 × escala), girado `angulo` grados.
    func telefono(_ img: CGImage, cx: Double, cy: Double, escala: Double = 1, angulo: Double = 0) {
        let sh = 1200.0, sw = sh * Double(img.width) / Double(img.height), bisel = 16.0
        let cuerpo = CGRect(x: -sw / 2 - bisel, y: -sh / 2 - bisel, width: sw + bisel * 2, height: sh + bisel * 2)
        ctx.saveGState()
        ctx.translateBy(x: cx, y: cy)
        ctx.rotate(by: angulo * .pi / 180)
        ctx.scaleBy(x: escala, y: escala)
        ctx.setShadow(offset: CGSize(width: 0, height: 40), blur: 90, color: color("#14161C", 0.30))
        ctx.addPath(CGPath(roundedRect: cuerpo, cornerWidth: 78, cornerHeight: 78, transform: nil))
        ctx.setFillColor(color("#111318"))
        ctx.fillPath()
        ctx.setShadow(offset: .zero, blur: 0, color: nil)
        let pantalla = cuerpo.insetBy(dx: bisel, dy: bisel)
        ctx.addPath(CGPath(roundedRect: pantalla, cornerWidth: 62, cornerHeight: 62, transform: nil))
        ctx.clip()
        imagen(img, pantalla)
        ctx.restoreGState()
    }

    /// Centro vertical que mantiene fijo el punto `pivote` (0–1 de la pantalla) al escalar `zoom` veces.
    func centroConZoom(cy: Double, escala: Double, pivote: Double, zoom: Double) -> Double {
        let p = cy + (pivote - 0.5) * 1200 * escala
        return p - (p - cy) * zoom
    }
}

func dinero(_ v: Double, prefijo: String?, sufijo: String?) -> String {
    let f = NumberFormatter()
    f.numberStyle = .decimal
    f.groupingSeparator = ","
    f.maximumFractionDigits = 0
    return (prefijo ?? "") + f.string(from: NSNumber(value: v.rounded(.down)))! + (sufijo ?? "")
}
