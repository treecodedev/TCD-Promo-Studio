import AVFoundation

/// Audio del video: efectos sintetizados al ritmo de las animaciones y, si se pide, música de fondo.
/// Los efectos van siempre, aunque el guion no traiga `audio`; para un video mudo: `"audio": { "efectos": false }`.
///
///   "audio": { "musica": "musica/pista.m4a", "volumen": 0.6, "desde": 12 }
struct Audio: Decodable {
    var efectos: Bool?          // efectos sincronizados; true si se omite
    var musica: String?         // ruta relativa a apps/<app> (o absoluta); .m4a, .mp3, .wav, .aiff
    var volumen: Double?        // de la música, 0–1; 0.6 si se omite
    var desde: Double?          // segundo de la música donde empieza; 0 si se omite
}

let muestrasPorSegundo = 48_000.0

/// Pista estéreo en memoria, a 48 kHz, que dura lo mismo que el video.
final class Pista {
    var izq: [Float], der: [Float]

    init(segundos: Double) {
        let n = Int((segundos * muestrasPorSegundo).rounded())
        izq = Array(repeating: 0, count: n)
        der = Array(repeating: 0, count: n)
    }

    /// Suma `s` empezando en el segundo `t`, con `ganancia` y paneo (-1 izquierda, 1 derecha).
    func sumar(_ s: [Float], en t: Double, ganancia: Double, paneo: Double = 0) {
        let inicio = Int((t * muestrasPorSegundo).rounded())
        let gi = Float(ganancia * min(1, 1 - paneo)), gd = Float(ganancia * min(1, 1 + paneo))
        for (i, x) in s.enumerated() {
            let j = inicio + i
            guard j >= 0 else { continue }
            guard j < izq.count else { break }
            izq[j] += x * gi
            der[j] += x * gd
        }
    }

    /// Limitador suave para que la suma de efectos y música no sature.
    func limitar() {
        for i in izq.indices {
            izq[i] = tanhf(izq[i])
            der[i] = tanhf(der[i])
        }
    }
}

/// Arma la pista del guion (nil si no lleva ni efectos ni música). Se calcula una vez y sirve para vertical y horizontal.
func pistaDeAudio(_ guion: Guion, carpetaApp: URL) -> Pista? {
    let audio = guion.audio ?? Audio()
    guard audio.efectos ?? true || audio.musica != nil else { return nil }
    let total = guion.escenas.reduce(0) { $0 + $1.dura }
    let pista = Pista(segundos: total)
    if let archivo = audio.musica {
        let url = archivo.hasPrefix("/") ? URL(fileURLWithPath: archivo) : carpetaApp.appendingPathComponent(archivo)
        mezclarMusica(url, en: pista, desde: audio.desde ?? 0, volumen: audio.volumen ?? 0.6)
    }
    if audio.efectos ?? true {
        var inicio = 0.0
        for (i, e) in guion.escenas.enumerated() {
            if i > 0 { pista.sumar(Sintetizador.whoosh(0.3), en: inicio - 0.18, ganancia: 0.3) }
            for ev in efectos(e) where ev.t < e.dura {
                pista.sumar(ev.sonido, en: inicio + ev.t, ganancia: ev.ganancia, paneo: ev.paneo)
            }
            inicio += e.dura
        }
    }
    pista.limitar()
    return pista
}

// MARK: Efectos por escena

struct Efecto {
    var t: Double               // segundo desde el inicio de la escena
    var sonido: [Float]
    var ganancia: Double
    var paneo = 0.0
}

/// Los efectos de una escena, con los mismos tiempos que sus animaciones en `Escenas.swift`.
/// Al agregar un tipo de escena, agrega aquí sus sonidos (sin `case`, la escena solo lleva el whoosh del corte).
func efectos(_ e: Escena) -> [Efecto] {
    let S = Sintetizador.self
    switch e.tipo {
    case "cifra":
        return [Efecto(t: 0, sonido: S.golpe(), ganancia: 0.55), Efecto(t: 0, sonido: S.pop(800), ganancia: 0.35)]
            + conteo(duracion: 1.1, ticks: 14)
            + [Efecto(t: 0.35, sonido: S.pop(520), ganancia: 0.22)]
    case "texto":
        return (e.lineas ?? []).enumerated().map { i, s in
            let resaltada = s.hasPrefix("*") && s.hasSuffix("*")
            return resaltada ? Efecto(t: Double(i) * 0.25, sonido: S.pop(720), ganancia: 0.6)
                             : Efecto(t: Double(i) * 0.25, sonido: S.pop(460), ganancia: 0.25)
        }
    case "telefono":
        var r: [Efecto] = []
        var retraso = 0.0
        switch e.movimiento ?? "fijo" {
        case "subir":
            r.append(Efecto(t: 0, sonido: S.whoosh(0.8), ganancia: 0.3))
            retraso = 0.4
        case "deslizar":
            r.append(Efecto(t: 0, sonido: S.whoosh(0.5), ganancia: 0.3, paneo: 0.5))
        default:
            break
        }
        return r + titular(e.titulo, retraso: retraso)
    case "tarjetas":
        let items = e.items ?? []
        guard !items.isEmpty else { return [] }
        let cada = e.dura / Double(items.count)
        return items.indices.flatMap { i -> [Efecto] in
            let t0 = Double(i) * cada
            let corte = i > 0 ? [Efecto(t: t0 - 0.12, sonido: S.whoosh(0.25), ganancia: 0.3)] : []
            return corte + [Efecto(t: t0, sonido: S.pop(650), ganancia: 0.45)]
                + conteo(duracion: 0.6, ticks: 8).map { var x = $0; x.t += t0; return x }
        }
    case "dosTelefonos":
        return [Efecto(t: 0, sonido: S.whoosh(0.6), ganancia: 0.25, paneo: -0.6),
                Efecto(t: 0.05, sonido: S.whoosh(0.6), ganancia: 0.25, paneo: 0.6)]
            + titular(e.titulo, retraso: 0.2)
    case "cierre":
        return [Efecto(t: 0, sonido: S.golpe(), ganancia: 0.4), Efecto(t: 0, sonido: S.pop(520), ganancia: 0.55),
                Efecto(t: 0.4, sonido: S.pop(700), ganancia: 0.2), Efecto(t: 0.6, sonido: S.pop(820), ganancia: 0.15),
                Efecto(t: 0.9, sonido: S.campana(), ganancia: 0.45)]
    default:
        return []
    }
}

/// Un pop suave por cada línea del titular (`Lienzo.titular`: una cada 0.14 s).
private func titular(_ lineas: [String]?, retraso: Double) -> [Efecto] {
    (lineas ?? []).indices.map { i in
        Efecto(t: retraso + Double(i) * 0.14, sonido: Sintetizador.pop(560 + Double(i) * 140), ganancia: 0.2)
    }
}

/// Ticks de una cifra que cuenta con `easeOut`: se espacian conforme el número frena.
private func conteo(duracion: Double, ticks: Int) -> [Efecto] {
    (1...ticks).map { k in
        let p = Double(k) / Double(ticks)
        let t = (1 - cbrt(1 - p)) * duracion        // inversa de easeOut
        return Efecto(t: t, sonido: Sintetizador.tic(1700 + Double(k) * 45), ganancia: 0.16)
    }
}

// MARK: Sintetizador

/// Sonidos cortos generados por código: no hay archivos ni licencias que cuidar.
/// El ruido usa una semilla fija para que el mismo guion suene igual en cada render.
enum Sintetizador {
    static let sr = muestrasPorSegundo

    /// Ruido filtrado con un pasabanda que sube: el "whoosh" de los cortes y de los teléfonos que entran.
    static func whoosh(_ dur: Double) -> [Float] {
        var semilla: UInt32 = 0x1234_5678
        var bajo = 0.0, banda = 0.0
        return normalizar((0..<Int(dur * sr)).map { i in
            let p = Double(i) / (dur * sr)
            semilla = semilla &* 1_664_525 &+ 1_013_904_223
            let ruido = Double(semilla) / Double(UInt32.max) * 2 - 1
            let fc = 350 * pow(10, p * 1.1)
            let f = 2 * sin(Double.pi * fc / sr)
            bajo += f * banda
            let alto = ruido - bajo - 0.7 * banda
            banda += f * alto
            let env = pow(sin(Double.pi * pow(p, 0.6)), 2)
            return Float(banda * env)
        })
    }

    /// Un "pop" con caída de tono: textos y tarjetas que entran con rebote.
    static func pop(_ tono: Double) -> [Float] {
        var fase = 0.0
        return normalizar((0..<Int(0.18 * sr)).map { i in
            let t = Double(i) / sr
            fase += 2 * Double.pi * tono * (1 + 1.2 * exp(-t / 0.015)) / sr
            return Float(sin(fase) * exp(-t / 0.045) * min(1, t / 0.002))
        })
    }

    /// Un tic corto y agudo: cada paso de una cifra que cuenta.
    static func tic(_ tono: Double) -> [Float] {
        normalizar((0..<Int(0.04 * sr)).map { i in
            let t = Double(i) / sr
            return Float(sin(2 * Double.pi * tono * t) * exp(-t / 0.008) * min(1, t / 0.001))
        })
    }

    /// Golpe grave que da peso a la primera cifra y al cierre.
    static func golpe() -> [Float] {
        var fase = 0.0
        return normalizar((0..<Int(0.35 * sr)).map { i in
            let t = Double(i) / sr
            fase += 2 * Double.pi * (55 + 95 * exp(-t / 0.04)) / sr
            return Float(sin(fase) * exp(-t / 0.1) * min(1, t / 0.003))
        })
    }

    /// Campana del botón de la tienda en el cierre.
    static func campana() -> [Float] {
        let parciales: [(Double, Double, Double)] = [(1046.5, 1, 0.45), (2093, 0.35, 0.25), (3148, 0.18, 0.15), (1568, 0.4, 0.35)]
        return normalizar((0..<Int(1.4 * sr)).map { i in
            let t = Double(i) / sr
            let x = parciales.reduce(0.0) { $0 + sin(2 * Double.pi * $1.0 * t) * $1.1 * exp(-t / $1.2) }
            return Float(x * min(1, t / 0.002))
        })
    }

    private static func normalizar(_ s: [Float]) -> [Float] {
        let pico = s.reduce(0) { max($0, abs($1)) }
        return pico > 0 ? s.map { $0 / pico } : s
    }
}

// MARK: Música

/// Lee la música, la pasa a 48 kHz y la suma a la pista con entrada y salida suaves.
private func mezclarMusica(_ url: URL, en pista: Pista, desde: Double, volumen: Double) {
    guard let archivo = try? AVAudioFile(forReading: url) else {
        print("Error: no se pudo leer la música \(url.path)")
        exit(1)
    }
    let entrada = archivo.processingFormat
    let canales = Int(entrada.channelCount)
    let formato = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: muestrasPorSegundo, channels: entrada.channelCount, interleaved: false)!
    guard let conversor = AVAudioConverter(from: entrada, to: formato),
          let salida = AVAudioPCMBuffer(pcmFormat: formato, frameCapacity: AVAudioFrameCount(pista.izq.count)) else {
        print("Error: formato de música no soportado en \(url.path)")
        exit(1)
    }
    archivo.framePosition = AVAudioFramePosition(desde * entrada.sampleRate)
    var fin = false, error: NSError?
    _ = conversor.convert(to: salida, error: &error) { cuantos, estado in
        guard !fin, let b = AVAudioPCMBuffer(pcmFormat: entrada, frameCapacity: cuantos),
              (try? archivo.read(into: b, frameCount: cuantos)) != nil, b.frameLength > 0 else {
            fin = true
            estado.pointee = .endOfStream
            return nil
        }
        estado.pointee = .haveData
        return b
    }
    if let error { print("Error al convertir la música: \(error)"); exit(1) }

    let n = Int(salida.frameLength), datos = salida.floatChannelData!
    if n < pista.izq.count {
        print("Aviso: la música dura \(String(format: "%.1f", Double(n) / muestrasPorSegundo)) s desde el segundo \(desde); el final del video queda sin música.")
    }
    let entra = 0.4 * muestrasPorSegundo, sale = 1.5 * muestrasPorSegundo
    let total = Double(pista.izq.count)
    for i in 0..<n {
        let env = min(1, Double(i) / entra, (total - Double(i)) / sale)
        let g = Float(volumen * max(env, 0))
        pista.izq[i] += datos[0][i] * g
        pista.der[i] += datos[canales > 1 ? 1 : 0][i] * g
    }
}

// MARK: Escritura

/// Convierte un tramo de la pista en un CMSampleBuffer PCM para `AVAssetWriterInput`.
func muestras(_ pista: Pista, desde inicio: Int, cuantas: Int) -> CMSampleBuffer {
    let formato = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: muestrasPorSegundo, channels: 2, interleaved: true)!
    let pcm = AVAudioPCMBuffer(pcmFormat: formato, frameCapacity: AVAudioFrameCount(cuantas))!
    pcm.frameLength = AVAudioFrameCount(cuantas)
    let dst = pcm.audioBufferList.pointee.mBuffers.mData!.assumingMemoryBound(to: Float.self)
    for i in 0..<cuantas {
        let j = inicio + i
        dst[2 * i] = j < pista.izq.count ? pista.izq[j] : 0
        dst[2 * i + 1] = j < pista.der.count ? pista.der[j] : 0
    }
    var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: CMTimeScale(muestrasPorSegundo)),
                                    presentationTimeStamp: CMTime(value: CMTimeValue(inicio), timescale: CMTimeScale(muestrasPorSegundo)),
                                    decodeTimeStamp: .invalid)
    var sb: CMSampleBuffer?
    CMSampleBufferCreate(allocator: nil, dataBuffer: nil, dataReady: false, makeDataReadyCallback: nil, refcon: nil,
                         formatDescription: formato.formatDescription, sampleCount: cuantas, sampleTimingEntryCount: 1,
                         sampleTimingArray: &timing, sampleSizeEntryCount: 0, sampleSizeArray: nil, sampleBufferOut: &sb)
    guard let sb, CMSampleBufferSetDataBufferFromAudioBufferList(sb, blockBufferAllocator: nil, blockBufferMemoryAllocator: nil,
                                                                  flags: 0, bufferList: pcm.audioBufferList) == noErr else {
        fatalError("No se pudo preparar el audio en la muestra \(inicio)")
    }
    return sb
}
