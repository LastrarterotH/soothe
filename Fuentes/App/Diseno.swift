import SwiftUI
import AppKit

/// Colores, letra y medidas en un solo lugar. Es el estilo de la suite (Seer, Scour): blanco, tinta y grises,
/// líneas finas, SF Pro y un solo rojo, reservado para la acción principal.
enum Diseno {
    static let tinta = Color(red: 0x11 / 255, green: 0x11 / 255, blue: 0x13 / 255)
    static let gris = Color(red: 0x6E / 255, green: 0x6E / 255, blue: 0x73 / 255)
    static let gris2 = Color(red: 0xA1 / 255, green: 0xA1 / 255, blue: 0xA6 / 255)
    static let linea = Color(red: 0xE5 / 255, green: 0xE5 / 255, blue: 0xEA / 255)
    static let suave = Color(red: 0xF5 / 255, green: 0xF5 / 255, blue: 0xF7 / 255)
    static let hover = Color(red: 0xEF / 255, green: 0xEF / 255, blue: 0xF2 / 255)
    static let rojo = Color(red: 0xE5 / 255, green: 0x28 / 255, blue: 0x1F / 255)       // solo Empezar y el punto de la marca
    static let rojoAppKit = NSColor(srgbRed: 0xE5 / 255, green: 0x28 / 255, blue: 0x1F / 255, alpha: 1)
    static let apagado = Color(red: 0xD9 / 255, green: 0xD9 / 255, blue: 0xDE / 255)     // barras vacías, aro sin elegir
    static let foco = Color(red: 0x2F / 255, green: 0x6B / 255, blue: 0xFF / 255)

    static let ancho: CGFloat = 540
    static let radio: CGFloat = 12
    static let filo: CGFloat = 0.5
    static let margen: CGFloat = 22          // padding lateral de cada fila

    /// Letra del sistema (SF Pro).
    static func letra(_ tamano: CGFloat, _ peso: Font.Weight = .regular) -> Font {
        .system(size: tamano, weight: peso)
    }

    /// Caja de una línea como la arma el navegador con SF Pro: ascendente (0,952 em) y descendente (0,241 em)
    /// redondeados por separado. Así las filas miden lo mismo que en Seer.
    static func altoLinea(_ tamano: CGFloat) -> CGFloat { (tamano * 0.952).rounded() + (tamano * 0.241).rounded() }

    static func espaciado(_ em: CGFloat, _ tamano: CGFloat) -> CGFloat { em * tamano }
}

/// Íconos de interfaz, trazados en una caja de 16 × 16.
enum Glifo {
    case matraz, alerta, audifonos, chev, flecha, onda

    fileprivate func trazos(_ p: inout Path) {
        switch self {
        case .matraz:
            p.move(to: CGPoint(x: 5.2, y: 2.2)); p.addLine(to: CGPoint(x: 10.8, y: 2.2))
            p.move(to: CGPoint(x: 6.5, y: 2.2)); p.addLine(to: CGPoint(x: 6.5, y: 6.3))
            p.addLine(to: CGPoint(x: 2.9, y: 12.3))
            p.addCurve(to: CGPoint(x: 3.9, y: 13.8), control1: CGPoint(x: 2.5, y: 13.0), control2: CGPoint(x: 3.0, y: 13.8))
            p.addLine(to: CGPoint(x: 12.1, y: 13.8))
            p.addCurve(to: CGPoint(x: 13.1, y: 12.3), control1: CGPoint(x: 13.0, y: 13.8), control2: CGPoint(x: 13.5, y: 13.0))
            p.addLine(to: CGPoint(x: 9.5, y: 6.3)); p.addLine(to: CGPoint(x: 9.5, y: 2.2))
            p.move(to: CGPoint(x: 4.9, y: 10.2)); p.addLine(to: CGPoint(x: 11.1, y: 10.2))
        case .alerta:
            p.move(to: CGPoint(x: 8, y: 2.2)); p.addLine(to: CGPoint(x: 14.2, y: 13.2)); p.addLine(to: CGPoint(x: 1.8, y: 13.2))
            p.closeSubpath()
            p.move(to: CGPoint(x: 8, y: 6.6)); p.addLine(to: CGPoint(x: 8, y: 9.6))
        case .chev:
            p.move(to: CGPoint(x: 4, y: 6)); p.addLine(to: CGPoint(x: 8, y: 10)); p.addLine(to: CGPoint(x: 12, y: 6))
        case .flecha:
            // Sale hacia arriba a la derecha: el enlace abre otra app.
            p.move(to: CGPoint(x: 4.6, y: 11.4)); p.addLine(to: CGPoint(x: 11.4, y: 4.6))
            p.move(to: CGPoint(x: 6.2, y: 4.6)); p.addLine(to: CGPoint(x: 11.4, y: 4.6)); p.addLine(to: CGPoint(x: 11.4, y: 9.8))
        case .onda:
            // La onda de la marca, en chico: dos vaivenes que se aquietan. El punto va aparte (`puntos`).
            p.addPath(Path(DibujoMarca.onda(desde: 1.6, quieta: 10.4, hasta: 11.4, centro: 8, amplitud: 5.6, vueltas: 1.5, caida: 1.7)))
        case .audifonos:
            // El arco de la cabeza y una almohadilla a cada lado.
            p.move(to: CGPoint(x: 2.6, y: 10.2))
            p.addLine(to: CGPoint(x: 2.6, y: 8.2))
            p.addCurve(to: CGPoint(x: 8, y: 2.6), control1: CGPoint(x: 2.6, y: 5.1), control2: CGPoint(x: 5.0, y: 2.6))
            p.addCurve(to: CGPoint(x: 13.4, y: 8.2), control1: CGPoint(x: 11.0, y: 2.6), control2: CGPoint(x: 13.4, y: 5.1))
            p.addLine(to: CGPoint(x: 13.4, y: 10.2))
            p.addRoundedRect(in: CGRect(x: 2.0, y: 9.0, width: 2.8, height: 4.6), cornerSize: CGSize(width: 1.1, height: 1.1))
            p.addRoundedRect(in: CGRect(x: 11.2, y: 9.0, width: 2.8, height: 4.6), cornerSize: CGSize(width: 1.1, height: 1.1))
        }
    }

    fileprivate var puntos: [(CGPoint, CGFloat)] {
        switch self {
        case .alerta: return [(CGPoint(x: 8, y: 11.4), 0.95)]
        case .onda: return [(CGPoint(x: 13.7, y: 8), 1.15)]
        default: return []
        }
    }
}

/// Un glifo de `tamano` pt con trazo `trazo` (en unidades de la caja de 16).
struct Icono: View {
    var glifo: Glifo
    var tamano: CGFloat = 16
    var trazo: CGFloat = 1.6

    var body: some View {
        Canvas { ctx, size in
            let k = size.width / 16
            ctx.scaleBy(x: k, y: k)
            var p = Path()
            glifo.trazos(&p)
            ctx.stroke(p, with: .foreground, style: StrokeStyle(lineWidth: trazo, lineCap: .round, lineJoin: .round))
            for (c, r) in glifo.puntos {
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)), with: .foreground)
            }
        }
        .frame(width: tamano, height: tamano)
        .accessibilityHidden(true)
    }
}

/// El logotipo: el nombre en negrita con el punto rojo sobre la línea base.
struct Logotipo: View {
    var tamano: CGFloat
    var texto: String = Marca.nombre
    var espaciado: CGFloat = -0.04

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: tamano * 0.05) {
            Text(texto)
                .font(Diseno.letra(tamano, .bold))
                .tracking(Diseno.espaciado(espaciado, tamano))
            Circle()
                .fill(Diseno.rojo)
                .frame(width: tamano * 0.19, height: tamano * 0.19)
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] }
        }
        .foregroundStyle(Diseno.tinta)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(texto)
    }
}

extension View {
    /// Alto fijo para una sola línea: el texto queda centrado en la caja.
    func altoDeLinea(_ alto: CGFloat) -> some View { frame(height: alto) }

    /// El alto de línea normal de SF Pro para ese tamaño (ver `Diseno.altoLinea`).
    func lineaCSS(_ tamano: CGFloat) -> some View { frame(height: Diseno.altoLinea(tamano)) }

    /// Filete de 1 pt arriba o abajo; suma su grosor al alto.
    @ViewBuilder func filete(_ borde: VerticalAlignment, _ color: Color, si: Bool = true) -> some View {
        if si {
            padding(borde == .top ? .top : .bottom, 1)
                .overlay(alignment: borde == .top ? .top : .bottom) { Rectangle().fill(color).frame(height: 1) }
        } else {
            self
        }
    }
}

/// Rótulo chico gris sobre un valor.
struct Rotulo: View {
    var texto: String
    var body: some View {
        Text(texto).font(Diseno.letra(11.5)).lineaCSS(11.5).foregroundStyle(Diseno.gris).padding(.bottom, 3)
    }
}

/// Opción de una lista de la que se elige una: aro fino, o aro grueso de tinta si está elegida.
struct Radio: View {
    var elegido: Bool
    var body: some View {
        Circle()
            .strokeBorder(elegido ? Diseno.tinta : Diseno.apagado, lineWidth: elegido ? 4.5 : 1.5)
            .frame(width: 16, height: 16)
            .accessibilityHidden(true)
    }
}

/// Cuánto respaldo tiene un sonido: tres barras, como las de señal. Las llenas van en tinta.
struct Medidor: View {
    var respaldo: Respaldo
    var body: some View {
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(1...3, id: \.self) { n in
                RoundedRectangle(cornerRadius: 1)
                    .fill(n <= respaldo.rawValue ? Diseno.tinta : Diseno.apagado)
                    .frame(width: 3, height: CGFloat(2 + 3 * n))
            }
        }
        .frame(height: 11, alignment: .bottom)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(respaldo.nombre)
    }
}

/// Deslizador fino: una línea, el tramo recorrido en tinta y una perilla redonda. Con `marca`, una raya señala
/// ese punto del recorrido y la perilla se pega a él al pasar cerca.
struct Deslizador: View {
    var valor: Double
    var perilla: CGFloat = 12
    var alto: CGFloat = 18
    var marca: Double? = nil
    var rotulo: String = "Volumen general"
    /// Avisa cuando empieza y cuando termina un arrastre.
    var alArrastrar: (Bool) -> Void = { _ in }
    var alCambiar: (Double) -> Void

    /// A cuántos puntos de la marca la perilla se pega a ella.
    private static let iman: CGFloat = 2

    var body: some View {
        GeometryReader { geo in
            let recorrido = max(1, geo.size.width - perilla)
            let x = CGFloat(max(0, min(1, valor))) * recorrido
            ZStack(alignment: .leading) {
                Capsule().fill(Diseno.apagado).frame(height: 2)
                if let marca {
                    Rectangle().fill(Diseno.gris2).frame(width: 1, height: 7)
                        .offset(x: CGFloat(marca) * recorrido + perilla / 2 - 0.5)
                }
                Capsule().fill(Diseno.tinta).frame(width: x + perilla / 2, height: 2)
                Circle().fill(Diseno.tinta).frame(width: perilla, height: perilla).offset(x: x)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { g in
                    alArrastrar(true)
                    var v = Double(max(0, min(1, (g.location.x - perilla / 2) / recorrido)))
                    if let marca, abs(CGFloat(v - marca)) * recorrido <= Self.iman { v = marca }
                    alCambiar(v)
                }
                .onEnded { _ in alArrastrar(false) })
        }
        .frame(height: alto)
        .accessibilityElement()
        .accessibilityLabel(rotulo)
        .accessibilityValue("\(Int((valor * 100).rounded())) por ciento")
        .accessibilityAdjustableAction { direccion in
            switch direccion {
            case .increment: alCambiar(min(1, valor + 0.05))
            case .decrement: alCambiar(max(0, valor - 0.05))
            @unknown default: break
            }
        }
    }
}
