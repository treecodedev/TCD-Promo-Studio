import CoreGraphics
import Foundation

/// Guion de un video: lista de escenas en orden. Ver README, "Tipos de escena".
struct Guion: Decodable {
    var formato: Formato?
    var audio: Audio?           // música y ajustes; sin él, el video lleva solo los efectos
    var escenas: [Escena]
}

enum Formato: String, Decodable, CaseIterable {
    case vertical, horizontal

    var tamano: CGSize { self == .vertical ? CGSize(width: 1080, height: 1920) : CGSize(width: 1920, height: 1080) }
}

/// Una escena. Cada `tipo` usa solo algunos campos; los demás se ignoran.
struct Escena: Decodable {
    var tipo: String            // cifra | texto | telefono | tarjetas | dosTelefonos | cierre
    var dura: Double            // segundos

    // texto y titular. `*palabra*` va en el color primario de la marca.
    var lineas: [String]?
    var titulo: [String]?

    // cifra
    var valor: Double?
    var prefijo: String?
    var sufijo: String?
    var texto: String?

    // telefono
    var toma: String?           // archivo en apps/<app>/tomas: .mp4, .png o .jpg
    var desde: Double?          // segundo de la toma donde empieza
    var velocidad: Double?      // 1 = normal
    var movimiento: String?     // fijo | subir | deslizar
    var angulo: Double?         // grados; con `deslizar`, el giro inicial
    var zoom: [Double]?         // [inicio, fin]
    var pivote: Double?         // 0–1: altura de la pantalla que queda fija en el zoom

    // tarjetas
    var items: [Tarjeta]?

    // dosTelefonos
    var izquierda: String?
    var derecha: String?
}

struct Tarjeta: Decodable {
    var valor: Double
    var prefijo: String?
    var sufijo: String?
    var etiqueta: String
    var estilo: String?         // primario | oscuro | claro
}

/// Identidad de la app: apps/<app>/marca.json. Las rutas son relativas a apps/<app>.
struct Marca: Decodable {
    var nombre: String
    var eslogan: String
    var tienda: String          // texto del botón final, p. ej. "Descárgala en Google Play"
    var icono: String
    var fuente: String?         // .ttf; sin ella, la fuente del sistema
    var colores: Colores

    struct Colores: Decodable {
        var primario: String    // "#C01025"
        var tinta: String
        var gris: String
        var fondo: String
    }
}
