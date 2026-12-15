import CoreGraphics
import Foundation

/// Recursos de la app que usan las escenas: tomas e ícono.
final class Recursos {
    let carpetaTomas: URL
    let icono: CGImage
    private var tomas: [String: Toma] = [:]

    init(carpetaApp: URL, marca: Marca) {
        carpetaTomas = carpetaApp.appendingPathComponent("tomas")
        icono = cargarImagen(carpetaApp.appendingPathComponent(marca.icono))
    }

    func toma(_ nombre: String?) -> Toma {
        guard let nombre else { fatalError("Falta el campo \"toma\" en una escena") }
        if let t = tomas[nombre] { return t }
        let t = Toma(carpetaTomas.appendingPathComponent(nombre))
        tomas[nombre] = t
        return t
    }
}

/// Dibuja la escena `e` en el segundo `t` (desde su inicio).
func dibujar(_ e: Escena, t: Double, en L: Lienzo, recursos R: Recursos, marca: Marca) {
    switch e.tipo {
    case "cifra": cifra(e, t, L)
    case "texto": texto(e, t, L)
    case "telefono": telefono(e, t, L, R)
    case "tarjetas": tarjetas(e, t, L)
    case "dosTelefonos": dosTelefonos(e, t, L, R)
    case "cierre": cierre(t, L, R, marca)
    default: fatalError("Tipo de escena desconocido: \(e.tipo)")
    }
}

/// Una cifra que cuenta desde 0 y un texto debajo: "$420 / sin cobrar.".
private func cifra(_ e: Escena, _ t: Double, _ L: Lienzo) {
    L.fondo()
    let cy = L.H * (L.vertical ? 0.47 : 0.5)
    let valor = (e.valor ?? 0) * easeOut(t / 1.1)
    L.linea([(dinero(valor, prefijo: e.prefijo, sufijo: e.sufijo), L.primario)], size: 250 * lerp(0.6, 1, easeBack(t / 0.4)), baseline: cy)
    let p = easeOut((t - 0.35) / 0.35)
    L.linea(L.tramos(e.texto ?? "", base: L.tinta), size: 112, baseline: cy + 160, alpha: p, dy: (1 - p) * 40)
}

/// Texto grande al centro; una línea toda resaltada (`*debe?*`) entra con rebote y más grande.
private func texto(_ e: Escena, _ t: Double, _ L: Lienzo) {
    L.fondo()
    let lineas = e.lineas ?? []
    let alto = 190.0
    let primera = L.H / 2 - Double(lineas.count - 1) * alto / 2 + 50
    for (i, s) in lineas.enumerated() {
        let inicio = Double(i) * 0.25
        let resaltada = s.hasPrefix("*") && s.hasSuffix("*")
        let y = primera + Double(i) * alto
        if resaltada {
            let pop = easeBack((t - inicio) / 0.35)
            L.linea(L.tramos(s, base: L.tinta), size: 170 * max(pop, 0.01), baseline: y, alpha: clamp((t - inicio) / 0.15))
        } else {
            let p = easeOut((t - inicio) / 0.3)
            L.linea(L.tramos(s, base: L.tinta), size: 140, baseline: y, alpha: p, dy: (1 - p) * 30)
        }
    }
}

/// La app en un teléfono con su titular. Movimientos: fijo, subir (entra girando desde abajo), deslizar (entra de lado).
private func telefono(_ e: Escena, _ t: Double, _ L: Lienzo, _ R: Recursos) {
    L.fondo()
    let base = L.telefonoBase
    let img = R.toma(e.toma).cuadro((e.desde ?? 0) + t * (e.velocidad ?? 1))
    let z = e.zoom.map { lerp($0[0], $0.count > 1 ? $0[1] : $0[0], easeInOut(t / e.dura)) } ?? 1
    var cx = base.cx, cy = L.centroConZoom(cy: base.cy, escala: base.escala, pivote: e.pivote ?? 0.5, zoom: z)
    var escala = base.escala * z, angulo = 0.0, retrasoTitulo = 0.0
    switch e.movimiento ?? "fijo" {
    case "subir":
        let p = easeOut(t / 0.9)
        cy = lerp(cy + L.H * 0.36, cy, p)
        escala *= lerp(0.85, 1, p)
        angulo = lerp(e.angulo ?? -14, 0, p)
        retrasoTitulo = 0.4
    case "deslizar":
        let a = e.angulo ?? 10
        cx = lerp(cx + 260 * base.escala, cx, easeOut(t / 0.6))
        angulo = lerp(a, a * 0.4, easeOut(t / e.dura))
    default:
        break
    }
    L.telefono(img, cx: cx, cy: cy, escala: escala, angulo: angulo)
    L.titular(e.titulo ?? [], t: t - retrasoTitulo)
}

/// Tarjetas a pantalla completa, una tras otra, con su cifra contando.
private func tarjetas(_ e: Escena, _ t: Double, _ L: Lienzo) {
    let items = e.items ?? []
    guard !items.isEmpty else { return L.fondo() }
    let cada = e.dura / Double(items.count)
    let i = min(Int(t / cada), items.count - 1), lt = t - Double(i) * cada
    let c = items[i]
    let (bg, fg, etiqueta): (CGColor, CGColor, CGColor) = switch c.estilo ?? "primario" {
    case "oscuro": (L.tinta, L.blanco, L.blanco.copy(alpha: 0.85)!)
    case "claro": (L.blanco, L.primario, L.tinta)
    default: (L.primario, L.blanco, L.blanco.copy(alpha: 0.85)!)
    }
    L.fondo(bg, brillo: false)
    let cy = L.H * (L.vertical ? 0.52 : 0.52)
    let valor = dinero(c.valor * easeOut(lt / 0.6), prefijo: c.prefijo, sufijo: c.sufijo)
    L.linea([(valor, fg)], size: 230 * easeBack(lt / 0.35), baseline: cy)
    let p = easeOut((lt - 0.15) / 0.3)
    L.linea([(c.etiqueta, etiqueta)], size: 64, weight: 600, baseline: cy + 110, alpha: p, dy: (1 - p) * 30)
}

/// Dos teléfonos que entran desde los lados.
private func dosTelefonos(_ e: Escena, _ t: Double, _ L: Lienzo, _ R: Recursos) {
    L.fondo()
    let p = easeOut(t / 0.8)
    let izq = R.toma(e.izquierda).cuadro(t), der = R.toma(e.derecha).cuadro(t)
    if L.vertical {
        L.telefono(izq, cx: lerp(-400, 330, p), cy: 1250, escala: 0.78, angulo: -7)
        L.telefono(der, cx: lerp(L.W + 400, L.W - 330, p), cy: 1300, escala: 0.78, angulo: 7)
    } else {
        L.telefono(izq, cx: L.W * 0.64, cy: lerp(L.H + 600, L.H / 2, p), escala: 0.6, angulo: -6)
        L.telefono(der, cx: lerp(L.W + 400, L.W * 0.85, p), cy: L.H / 2 + 40, escala: 0.6, angulo: 6)
    }
    L.titular(e.titulo ?? [], t: t - 0.2)
}

/// Cierre: ícono, nombre, eslogan y botón de la tienda.
private func cierre(_ t: Double, _ L: Lienzo, _ R: Recursos, _ m: Marca) {
    L.fondo()
    let v = L.vertical
    let iconoY = v ? 700.0 : 300.0, lado = (v ? 300.0 : 240.0) * max(easeBack(t / 0.5), 0.01)
    let r = CGRect(x: L.W / 2 - lado / 2, y: iconoY - lado / 2, width: lado, height: lado)
    let forma = CGPath(roundedRect: r, cornerWidth: lado * 0.22, cornerHeight: lado * 0.22, transform: nil)
    L.ctx.saveGState()
    L.ctx.setShadow(offset: CGSize(width: 0, height: 30), blur: 60, color: L.primario.copy(alpha: 0.35))
    L.ctx.addPath(forma)
    L.ctx.setFillColor(L.primario)
    L.ctx.fillPath()
    L.ctx.restoreGState()
    L.ctx.saveGState()
    L.ctx.addPath(forma)
    L.ctx.clip()
    L.imagen(R.icono, r)
    L.ctx.restoreGState()

    let nombreY = v ? 1020.0 : 590.0, esloganY = nombreY + (v ? 90 : 80), botonY = esloganY + (v ? 80 : 60)
    let p1 = easeOut((t - 0.4) / 0.4), p2 = easeOut((t - 0.6) / 0.4), p3 = easeOut((t - 0.9) / 0.4)
    L.linea([(m.nombre, L.tinta)], size: v ? 140 : 120, baseline: nombreY, alpha: p1, dy: (1 - p1) * 40)
    L.linea([(m.eslogan, L.gris)], size: v ? 58 : 50, weight: 500, baseline: esloganY, alpha: p2, dy: (1 - p2) * 30)
    guard p3 > 0 else { return }
    let boton = CGRect(x: L.W / 2 - 330, y: botonY + (1 - p3) * 30, width: 660, height: v ? 120 : 110)
    L.ctx.saveGState()
    L.ctx.setAlpha(p3)
    L.ctx.addPath(CGPath(roundedRect: boton, cornerWidth: boton.height / 2, cornerHeight: boton.height / 2, transform: nil))
    L.ctx.setFillColor(L.tinta)
    L.ctx.fillPath()
    L.ctx.restoreGState()
    L.linea([(m.tienda, L.blanco)], size: 46, weight: 700, baseline: boton.midY + 16, alpha: p3)
}
