// Hoja de contactos de un video: una cuadrícula con un cuadro cada tanto y su segundo.
// Sirve para analizar videos de referencia y revisar un render sin verlo entero.
//
//   swift herramientas/hoja.swift <video> <salida.jpg> [cuadros por segundo = 1] [columnas = auto]
import AppKit
import AVFoundation

let a = CommandLine.arguments
guard a.count >= 3 else {
    print("Uso: swift herramientas/hoja.swift <video> <salida.jpg> [cuadros por segundo] [columnas]")
    exit(2)
}
let asset = AVURLAsset(url: URL(fileURLWithPath: a[1]))
let duracion = CMTimeGetSeconds(asset.duration)
let cps = a.count > 3 ? Double(a[3]) ?? 1 : 1
let gen = AVAssetImageGenerator(asset: asset)
gen.appliesPreferredTrackTransform = true
gen.maximumSize = CGSize(width: 360, height: 360)
gen.requestedTimeToleranceBefore = .zero
gen.requestedTimeToleranceAfter = .zero

var cuadros: [(Double, CGImage)] = []
var t = 0.0
while t < duracion {
    if let img = try? gen.copyCGImage(at: CMTime(seconds: t, preferredTimescale: 600), actualTime: nil) { cuadros.append((t, img)) }
    t += 1 / cps
}
guard let primero = cuadros.first?.1 else { print("El video no tiene cuadros"); exit(1) }

let vertical = primero.height > primero.width
let cols = a.count > 4 ? Int(a[4]) ?? 8 : (vertical ? 10 : 6)
let cw = vertical ? 150.0 : 260.0, ch = cw * Double(primero.height) / Double(primero.width), etiqueta = 22.0
let filas = (cuadros.count + cols - 1) / cols
let W = Int(Double(cols) * cw), H = Int(Double(filas) * (ch + etiqueta))
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: W, pixelsHigh: H, bitsPerSample: 8, samplesPerPixel: 4,
                           hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
NSColor.white.setFill()
NSRect(x: 0, y: 0, width: W, height: H).fill()
for (i, (seg, img)) in cuadros.enumerated() {
    let x = Double(i % cols) * cw
    let y = Double(H) - Double(i / cols + 1) * (ch + etiqueta)
    NSImage(cgImage: img, size: .zero).draw(in: NSRect(x: x, y: y + etiqueta, width: cw - 4, height: ch))
    (String(format: "%.1f s", seg) as NSString).draw(at: NSPoint(x: x + 4, y: y + 4),
        withAttributes: [.font: NSFont.boldSystemFont(ofSize: 13), .foregroundColor: NSColor.black])
}
NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .jpeg, properties: [.compressionFactor: 0.7])!.write(to: URL(fileURLWithPath: a[2]))
print("\(a[2]): \(cuadros.count) cuadros de \(String(format: "%.1f", duracion)) s")
