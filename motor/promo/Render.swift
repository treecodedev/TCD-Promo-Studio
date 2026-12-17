import AVFoundation
import CoreText

let cuadrosPorSegundo = 30.0

/// Escribe el video cuadro por cuadro (H.264, 30 fps; AAC 48 kHz si hay `audio`) y devuelve su duración en segundos.
func renderizar(_ guion: Guion, formato: Formato, marca: Marca, fuente: CTFontDescriptor?, recursos: Recursos, audio: Pista?, salida: URL) -> Double {
    let W = Int(formato.tamano.width), H = Int(formato.tamano.height)
    let total = guion.escenas.reduce(0) { $0 + $1.dura }
    let cuadros = Int((total * cuadrosPorSegundo).rounded())

    try? FileManager.default.removeItem(at: salida)
    guard let writer = try? AVAssetWriter(outputURL: salida, fileType: .mp4) else { fatalError("No se pudo crear \(salida.path)") }
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: W, AVVideoHeightKey: H,
        AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 14_000_000, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel],
    ])
    input.expectsMediaDataInRealTime = false
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: W, kCVPixelBufferHeightKey as String: H,
    ])
    writer.add(input)
    let entradaAudio = audio.map { _ in
        AVAssetWriterInput(mediaType: .audio, outputSettings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: muestrasPorSegundo, AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 192_000,
        ])
    }
    if let entradaAudio {
        entradaAudio.expectsMediaDataInRealTime = false
        writer.add(entradaAudio)
    }
    let muestrasPorCuadro = Int(muestrasPorSegundo / cuadrosPorSegundo)
    writer.startWriting()
    writer.startSession(atSourceTime: .zero)

    func cuadro(_ f: Int) -> CVPixelBuffer {
        var t = Double(f) / cuadrosPorSegundo
        var escena = guion.escenas[0]
        for e in guion.escenas {
            escena = e
            if t < e.dura { break }
            t -= e.dura
        }
        var pb: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &pb)
        guard let buffer = pb else { fatalError("Sin memoria para el cuadro \(f)") }
        CVPixelBufferLockBaseAddress(buffer, [])
        let ctx = CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: W, height: H, bitsPerComponent: 8,
                            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
        ctx.translateBy(x: 0, y: CGFloat(H))
        ctx.scaleBy(x: 1, y: -1)
        ctx.interpolationQuality = .high
        dibujar(escena, t: t, en: Lienzo(ctx: ctx, formato: formato, marca: marca, fuente: fuente), recursos: recursos, marca: marca)
        CVPixelBufferUnlockBaseAddress(buffer, [])
        return buffer
    }

    // Cada pista se alimenta en su cola cuando el escritor la pide: así puede intercalarlas sin que una bloquee a la otra.
    let pistas = DispatchGroup()
    pistas.enter()
    var f = 0
    input.requestMediaDataWhenReady(on: DispatchQueue(label: "promo.video")) {
        while input.isReadyForMoreMediaData && f < cuadros {
            adaptor.append(cuadro(f), withPresentationTime: CMTime(value: CMTimeValue(f), timescale: CMTimeScale(cuadrosPorSegundo)))
            f += 1
        }
        if f == cuadros {
            f += 1
            input.markAsFinished()
            pistas.leave()
        }
    }
    if let audio, let entradaAudio {
        pistas.enter()
        let total = cuadros * muestrasPorCuadro, bloque = muestrasPorCuadro * 3
        var m = 0
        entradaAudio.requestMediaDataWhenReady(on: DispatchQueue(label: "promo.audio")) {
            while entradaAudio.isReadyForMoreMediaData && m < total {
                entradaAudio.append(muestras(audio, desde: m, cuantas: min(bloque, total - m)))
                m += bloque
            }
            if m >= total && m != Int.max {
                m = Int.max
                entradaAudio.markAsFinished()
                pistas.leave()
            }
        }
    }
    pistas.wait()
    let listo = DispatchSemaphore(value: 0)
    writer.finishWriting { listo.signal() }
    listo.wait()
    if writer.status != .completed { fatalError("Error al escribir el video: \(String(describing: writer.error))") }
    return total
}
