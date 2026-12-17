// Arma un video promocional a partir de un guion JSON y la marca de la app.
//
//   swift run -c release promo apps/<app>/guiones/<guion>.json [--formato vertical|horizontal|ambos] [--salida archivo.mp4]
//
// La salida por omisión es salidas/<app>/<guion>-<formato>.mp4. Lleva efectos de sonido salvo `"audio": { "efectos": false }` (ver Audio.swift).
import AVFoundation
import CoreText
import Foundation

func uso() -> Never {
    print("Uso: promo apps/<app>/guiones/<guion>.json [--formato vertical|horizontal|ambos] [--salida archivo.mp4]")
    exit(2)
}

var argumentos = Array(CommandLine.arguments.dropFirst())
func opcion(_ nombre: String) -> String? {
    guard let i = argumentos.firstIndex(of: nombre), i + 1 < argumentos.count else { return nil }
    let v = argumentos[i + 1]
    argumentos.removeSubrange(i...i + 1)
    return v
}
let formatoPedido = opcion("--formato")
let salidaPedida = opcion("--salida")
guard argumentos.count == 1 else { uso() }

let guionURL = URL(fileURLWithPath: argumentos[0]).standardizedFileURL
let carpetaApp = guionURL.deletingLastPathComponent().deletingLastPathComponent()
let raiz = carpetaApp.deletingLastPathComponent().deletingLastPathComponent()
let nombreApp = carpetaApp.lastPathComponent
let nombreGuion = guionURL.deletingPathExtension().lastPathComponent

func leer<T: Decodable>(_ tipo: T.Type, _ url: URL) -> T {
    do {
        return try JSONDecoder().decode(tipo, from: Data(contentsOf: url))
    } catch {
        print("Error al leer \(url.path): \(error)")
        exit(1)
    }
}
let guion = leer(Guion.self, guionURL)
let marca = leer(Marca.self, carpetaApp.appendingPathComponent("marca.json"))
let fuente: CTFontDescriptor? = marca.fuente.flatMap { f in
    (CTFontManagerCreateFontDescriptorsFromURL(carpetaApp.appendingPathComponent(f) as CFURL) as? [CTFontDescriptor])?.first
}
let recursos = Recursos(carpetaApp: carpetaApp, marca: marca)
let audio = pistaDeAudio(guion, carpetaApp: carpetaApp)

let formatos: [Formato] = switch formatoPedido {
case nil: [guion.formato ?? .vertical]
case "ambos": Formato.allCases
case let f?: [Formato(rawValue: f) ?? { uso() }()]
}

for formato in formatos {
    let salida = salidaPedida.map { URL(fileURLWithPath: $0) }
        ?? raiz.appendingPathComponent("salidas/\(nombreApp)/\(nombreGuion)-\(formato.rawValue).mp4")
    try? FileManager.default.createDirectory(at: salida.deletingLastPathComponent(), withIntermediateDirectories: true)
    let segundos = renderizar(guion, formato: formato, marca: marca, fuente: fuente, recursos: recursos, audio: audio, salida: salida)
    print("listo: \(salida.path) (\(String(format: "%.1f", segundos)) s, \(formato.rawValue))")
}
