import CoreGraphics
import Foundation

/// Dibujo de la marca: una onda que se aquieta hasta quedar en una línea, y el punto rojo al final.
/// Solo usa CoreGraphics: lo compilan también la herramienta del ícono y las pruebas.
enum DibujoMarca {
    private static let espacio = CGColorSpace(name: CGColorSpace.sRGB)!
    static let tinta = CGColor(colorSpace: espacio, components: [0x11 / 255.0, 0x11 / 255.0, 0x13 / 255.0, 1])!
    static let rojo = CGColor(colorSpace: espacio, components: [0xE5 / 255.0, 0x28 / 255.0, 0x1F / 255.0, 1])!

    /// Contexto RGBA con origen arriba a la izquierda y unidades en puntos de `ancho` × `alto`.
    private static func contexto(ancho: Int, alto: Int, escala: CGFloat = 1) -> CGContext? {
        guard let ctx = CGContext(data: nil, width: ancho, height: alto, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: espacio, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        ctx.translateBy(x: 0, y: CGFloat(alto))
        ctx.scaleBy(x: escala, y: -escala)
        return ctx
    }

    /// Rectángulo de esquinas continuas (como los íconos de macOS) de radio nominal `r`.
    private static func squircle(_ rect: CGRect, radio r: CGFloat) -> CGPath {
        let p = CGMutablePath()
        func esquina(_ t: (CGFloat, CGFloat) -> CGPoint) {
            p.addLine(to: t(1.52866483 * r, 0))
            p.addCurve(to: t(0.63149379 * r, 0.07491139 * r), control1: t(1.08849296 * r, 0), control2: t(0.86840694 * r, 0))
            p.addCurve(to: t(0.07491139 * r, 0.63149379 * r), control1: t(0.37282383 * r, 0.16905899 * r), control2: t(0.16905899 * r, 0.37282383 * r))
            p.addCurve(to: t(0, 1.52866483 * r), control1: t(0, 0.86840694 * r), control2: t(0, 1.08849296 * r))
        }
        p.move(to: CGPoint(x: rect.minX + 1.52866483 * r, y: rect.minY))
        esquina { CGPoint(x: rect.maxX - $0, y: rect.minY + $1) }
        esquina { CGPoint(x: rect.maxX - $1, y: rect.maxY - $0) }
        esquina { CGPoint(x: rect.minX + $0, y: rect.maxY - $1) }
        esquina { CGPoint(x: rect.minX + $1, y: rect.minY + $0) }
        p.closeSubpath()
        return p
    }

    /// La onda: parte con toda su amplitud, se va apagando y termina en una línea quieta.
    /// - desde, hasta: x donde empieza la onda y donde termina la línea quieta.
    /// - quieta: x donde la onda ya es una línea.
    /// - centro: y de la línea. amplitud: alto de la envolvente al partir. caida: qué tan rápido se apaga.
    /// - vueltas: cuántas ondas completas; entero o entero y medio, para que llegue a la línea sin quiebre.
    /// Con el origen arriba, el primer vaivén sube.
    static func onda(desde: CGFloat, quieta: CGFloat, hasta: CGFloat, centro: CGFloat, amplitud: CGFloat,
                     vueltas: CGFloat, caida: CGFloat) -> CGPath {
        let p = CGMutablePath()
        let pasos = pasosOnda
        p.move(to: CGPoint(x: desde, y: centro))
        for i in 1...pasos {
            let u = CGFloat(i) / CGFloat(pasos)
            // La envolvente llega a cero justo en `quieta`: una exponencial multiplicada por una caída suave al final.
            let envolvente = exp(-caida * u) * (1 - u * u * u)
            let y = centro - amplitud * envolvente * sin(2 * .pi * vueltas * u)
            p.addLine(to: CGPoint(x: desde + (quieta - desde) * u, y: y))
        }
        p.addLine(to: CGPoint(x: hasta, y: centro))
        return p
    }

    /// Ícono de la app: squircle blanco de 824 dentro de 1024 (retícula de macOS) con la onda y el punto; transparente por fuera.
    static func iconoApp(lado: Int) -> CGImage? {
        guard lado > 0, let ctx = contexto(ancho: lado, alto: lado, escala: CGFloat(lado) / 1024) else { return nil }
        ctx.translateBy(x: 100, y: 100)
        ctx.scaleBy(x: 824.0 / 1024, y: 824.0 / 1024)

        let caja = CGRect(x: 0, y: 0, width: 1024, height: 1024)
        ctx.saveGState()
        ctx.addPath(squircle(caja, radio: 230))
        ctx.clip()
        let degradado = CGGradient(colorsSpace: espacio, colors: [
            CGColor(colorSpace: espacio, components: [1, 1, 1, 1])!,
            CGColor(colorSpace: espacio, components: [0xEE / 255.0, 0xEE / 255.0, 0xF1 / 255.0, 1])!,
        ] as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(degradado, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: 1024), options: [])
        ctx.restoreGState()

        // Filo: 4 de ancho al 8 % de negro, a 2 del borde.
        ctx.addPath(squircle(CGRect(x: 2, y: 2, width: 1020, height: 1020), radio: 228))
        ctx.setStrokeColor(CGColor(colorSpace: espacio, components: [0, 0, 0, 0.08])!)
        ctx.setLineWidth(4)
        ctx.strokePath()

        ctx.addPath(onda(desde: 178, quieta: 640, hasta: 722, centro: 512, amplitud: 240, vueltas: 3.5, caida: 2.0))
        ctx.setStrokeColor(tinta)
        ctx.setLineWidth(46)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.strokePath()
        ctx.setFillColor(rojo)
        ctx.fillEllipse(in: CGRect(x: 808 - 46, y: 512 - 46, width: 92, height: 92))
        return ctx.makeImage()
    }

    // MARK: Barra de menús

    /// Caja del dibujo de la barra, en puntos.
    static let cajaBarra = CGSize(width: 24, height: 16)
    /// Centro y radio del punto de la barra.
    static let puntoBarra = (centro: CGPoint(x: 21.4, y: 8), radio: CGFloat(1.9))
    static let trazoBarra: CGFloat = 1.5

    /// Las medidas de la onda de la barra dentro de su caja. De aquí sale también la Onda viva (`DibujoOnda`):
    /// quieta, es este mismo dibujo.
    static let formaBarra = (desde: CGFloat(1.2), quieta: CGFloat(14.6), hasta: CGFloat(17.2), centro: CGFloat(8),
                             amplitud: CGFloat(7.0), vueltas: CGFloat(2.5), caida: CGFloat(2.2))
    /// En cuántos tramos se traza la onda.
    static let pasosOnda = 240

    /// La onda de la barra de menús en su caja de 24 × 16 (origen arriba a la izquierda).
    static func ondaBarra() -> CGPath {
        let f = formaBarra
        return onda(desde: f.desde, quieta: f.quieta, hasta: f.hasta, centro: f.centro, amplitud: f.amplitud,
                    vueltas: f.vueltas, caida: f.caida)
    }

    /// El dibujo completo de la barra (onda y punto) en negro sobre transparente, a `escala` píxeles por punto.
    static func marcaBarra(escala: Int) -> CGImage? {
        guard escala > 0,
              let ctx = contexto(ancho: Int(cajaBarra.width) * escala, alto: Int(cajaBarra.height) * escala, escala: CGFloat(escala))
        else { return nil }
        let negro = CGColor(colorSpace: espacio, components: [0, 0, 0, 1])!
        ctx.addPath(ondaBarra())
        ctx.setStrokeColor(negro)
        ctx.setLineWidth(trazoBarra)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.strokePath()
        ctx.setFillColor(negro)
        let c = puntoBarra.centro, r = puntoBarra.radio
        ctx.fillEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
        return ctx.makeImage()
    }
}
