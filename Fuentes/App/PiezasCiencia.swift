import SwiftUI
import AppKit

// Las piezas con que se arma "La ciencia": texto, enlaces, marcas y hallazgos.

/// Texto corrido que se puede seleccionar y copiar.
struct Parrafo: View {
    var texto: String
    var tamano: CGFloat = 13.5
    var color: Color = Diseno.tinta

    var body: some View {
        Text(texto)
            .font(Diseno.letra(tamano))
            .lineSpacing(tamano * 0.3)
            .foregroundStyle(color)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .textSelection(.enabled)
    }
}

/// Una parte de la guía: línea fina, título y contenido.
struct Seccion<Contenido: View>: View {
    var titulo: String
    @ViewBuilder var contenido: Contenido

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(titulo)
                .font(Diseno.letra(17, .bold)).tracking(Diseno.espaciado(-0.015, 17)).lineaCSS(17)
                .padding(.top, 16).padding(.bottom, 12)
                .accessibilityAddTraits(.isHeader)
            contenido
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .filete(.top, Diseno.linea)
        .padding(.top, 24)
    }
}

/// El nombre chico de una parte de una ficha.
struct Subtitulo: View {
    var texto: String
    var glifo: Glifo? = nil

    var body: some View {
        HStack(alignment: .center, spacing: 5) {
            if let glifo { Icono(glifo: glifo, tamano: 13, trazo: 1.6) }
            Text(texto).font(Diseno.letra(12, .semibold))
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: Diseno.altoLinea(12), alignment: .leading)
        }
        .foregroundStyle(Diseno.tinta)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Texto que abre una dirección en el navegador.
struct Enlace: View {
    var texto: String
    var direccion: String
    var ayuda: String? = nil
    /// En cuántas líneas puede partirse el texto si no cabe. Un crédito con varios nombres no se corta: baja de línea.
    var lineas = 1
    @State private var encima = false

    var body: some View {
        Button {
            if let u = URL(string: direccion) { NSWorkspace.shared.open(u) }
        } label: {
            HStack(alignment: .center, spacing: 3) {
                Text(texto).font(Diseno.letra(12)).lineLimit(lineas)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: lineas > 1)
                Icono(glifo: .flecha, tamano: 11, trazo: 1.5)
            }
            .foregroundStyle(encima ? Diseno.tinta : Diseno.gris)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { encima = $0 }
        .help(ayuda ?? direccion)
        .accessibilityHint("Abre el navegador")
    }
}

/// La cita completa de un estudio; al tocarla se abre por su DOI.
struct FilaEstudio: View {
    var estudio: Estudio
    @State private var encima = false

    var body: some View {
        Button { NSWorkspace.shared.open(estudio.enlace) } label: {
            HStack(alignment: .top, spacing: 6) {
                Text(estudio.cita)
                    .font(Diseno.letra(12.5)).lineSpacing(2.5)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Icono(glifo: .flecha, tamano: 12, trazo: 1.5).padding(.top, 2)
            }
            .foregroundStyle(encima ? Diseno.tinta : Diseno.gris)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { encima = $0 }
        .help("doi.org/" + estudio.doi)
        .accessibilityHint("Abre el estudio en el navegador")
    }
}

/// Un rótulo gris con su párrafo.
struct Apartado: View {
    var titulo: String
    var texto: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rotulo(texto: titulo)
            Parrafo(texto: texto)
        }
    }
}

/// La marca de un hallazgo: a favor (lleno con un visto), a medias (medio lleno), en contra (una equis) o sin estudios (aro punteado).
struct MarcaVeredicto: View {
    var veredicto: Veredicto
    var tamano: CGFloat = 18

    var body: some View {
        Canvas { ctx, size in
            let k = size.width / 18
            ctx.scaleBy(x: k, y: k)
            let aro = Path(ellipseIn: CGRect(x: 0.9, y: 0.9, width: 16.2, height: 16.2))
            switch veredicto {
            case .aFavor:
                ctx.fill(Path(ellipseIn: CGRect(x: 0, y: 0, width: 18, height: 18)), with: .color(Diseno.tinta))
                var visto = Path()
                visto.move(to: CGPoint(x: 5.1, y: 9.4))
                visto.addLine(to: CGPoint(x: 7.9, y: 12.1))
                visto.addLine(to: CGPoint(x: 12.9, y: 6.3))
                ctx.stroke(visto, with: .color(.white), style: StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round))
            case .aMedias:
                var mitad = Path()
                mitad.move(to: CGPoint(x: 9, y: 0.9))
                mitad.addArc(center: CGPoint(x: 9, y: 9), radius: 8.1, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: true)
                mitad.closeSubpath()
                ctx.fill(mitad, with: .color(Diseno.tinta))
                ctx.stroke(aro, with: .color(Diseno.tinta), lineWidth: 1.8)
            case .enContra:
                ctx.stroke(aro, with: .color(Diseno.gris), lineWidth: 1.8)
                var equis = Path()
                equis.move(to: CGPoint(x: 6.1, y: 6.1)); equis.addLine(to: CGPoint(x: 11.9, y: 11.9))
                equis.move(to: CGPoint(x: 11.9, y: 6.1)); equis.addLine(to: CGPoint(x: 6.1, y: 11.9))
                ctx.stroke(equis, with: .color(Diseno.gris), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            case .sinEstudios:
                ctx.stroke(aro, with: .color(Diseno.gris2), style: StrokeStyle(lineWidth: 1.8, lineCap: .round, dash: [0.1, 3.53]))
            }
        }
        .frame(width: tamano, height: tamano)
        .accessibilityLabel(veredicto.nombre)
    }
}

/// Un hallazgo: su marca, la cifra para recordar, la frase y el estudio del que sale.
struct FilaHallazgo: View {
    var hallazgo: Hallazgo
    /// Los consejos de uso van sin marca: dicen qué usaron los estudios, no qué resultado dieron.
    var conMarca = true

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            if conMarca { MarcaVeredicto(veredicto: hallazgo.veredicto).padding(.top, 5) }
            VStack(alignment: .leading, spacing: 1) {
                Text(hallazgo.cifra)
                    .font(Diseno.letra(23, .bold)).tracking(Diseno.espaciado(-0.02, 23))
                    .lineLimit(1).minimumScaleFactor(0.55)
                    .frame(height: 27, alignment: .bottomLeading)
                Text(hallazgo.unidad).font(Diseno.letra(11.5)).foregroundStyle(Diseno.gris).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(width: 88, alignment: .leading)
            VStack(alignment: .leading, spacing: 7) {
                Parrafo(texto: hallazgo.frase)
                if let comparacion = hallazgo.comparacion { BarrasComparacion(comparacion: comparacion) }
                if let estudio = hallazgo.estudio {
                    Enlace(texto: estudio.corta, direccion: estudio.enlace.absoluteString, ayuda: estudio.cita)
                }
            }
            .padding(.top, 5)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel((conMarca ? hallazgo.veredicto.nombre + ". " : "") + "\(hallazgo.cifra) \(hallazgo.unidad). \(hallazgo.frase)")
    }
}

/// Los números de un estudio, lado a lado.
struct BarrasComparacion: View {
    var comparacion: Comparacion

    var body: some View {
        let mayor = comparacion.barras.map(\.valor).max() ?? 1
        VStack(alignment: .leading, spacing: 5) {
            Text(comparacion.titulo).font(Diseno.letra(11.5)).foregroundStyle(Diseno.gris)
            ForEach(comparacion.barras) { barra in
                HStack(alignment: .center, spacing: 8) {
                    Text(barra.rotulo)
                        .font(Diseno.letra(12)).foregroundStyle(barra.destacada ? Diseno.tinta : Diseno.gris)
                        .lineLimit(1).minimumScaleFactor(0.85)
                        .frame(width: 148, alignment: .leading)
                    Capsule()
                        .fill(barra.destacada ? Diseno.tinta : Diseno.apagado)
                        .frame(height: 8)
                        .frame(maxWidth: .infinity)
                        .scaleEffect(x: CGFloat(max(0.02, barra.valor / mayor)), y: 1, anchor: .leading)
                    Text(barra.texto)
                        .font(Diseno.letra(12, .semibold)).foregroundStyle(barra.destacada ? Diseno.tinta : Diseno.gris)
                        .frame(width: 38, alignment: .trailing)
                }
            }
        }
        .padding(EdgeInsets(top: 9, leading: 12, bottom: 10, trailing: 12))
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Diseno.suave))
    }
}

/// Las advertencias de una ficha: lo que hay que tener presente antes de fiarse.
struct ListaOjo: View {
    var lineas: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Subtitulo(texto: "Ojo", glifo: .alerta)
            ForEach(lineas, id: \.self) { linea in
                HStack(alignment: .firstTextBaseline, spacing: 9) {
                    Circle().fill(Diseno.gris2).frame(width: 4, height: 4).alignmentGuide(.firstTextBaseline) { $0[.bottom] + 4 }
                    Parrafo(texto: linea, tamano: 13)
                }
            }
        }
    }
}

/// El botón que despliega el texto completo.
struct BotonDetalle: View {
    var abierto: Bool
    var cerrado: String = "Leer el detalle"
    var abiertoTexto: String = "Cerrar el detalle"
    var alTocar: () -> Void
    @State private var encima = false

    var body: some View {
        Button(action: alTocar) {
            HStack(alignment: .center, spacing: 4) {
                Text(abierto ? abiertoTexto : cerrado).font(Diseno.letra(12.5, .medium))
                Icono(glifo: .chev, tamano: 13, trazo: 1.6).rotationEffect(.degrees(abierto ? 180 : 0))
            }
            .foregroundStyle(encima ? Diseno.tinta : Diseno.gris)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { encima = $0 }
    }
}

/// Las cinco filas del tablero en chico, con una resaltada: dónde va esta familia en una mezcla.
struct Capas: View {
    var resaltada: Familia

    var body: some View {
        Canvas { ctx, size in
            let n = Familia.allCases.count
            let paso = size.height / CGFloat(n)
            for (i, familia) in Familia.allCases.enumerated() {
                let si = familia == resaltada
                var linea = Path()
                let y = paso * (CGFloat(i) + 0.5)
                linea.move(to: CGPoint(x: 1, y: y))
                linea.addLine(to: CGPoint(x: size.width - 1, y: y))
                ctx.stroke(linea, with: .color(si ? Diseno.tinta : Diseno.apagado), style: StrokeStyle(lineWidth: si ? 2.4 : 1.4, lineCap: .round))
            }
        }
        .frame(width: 16, height: 16)
        .accessibilityHidden(true)
    }
}

extension View {
    /// El texto completo que se despliega bajo "Leer el detalle": metido tras un filete, para que se lea como anexo.
    func comoDetalle() -> some View {
        padding(.leading, 15)
            .overlay(alignment: .leading) {
                RoundedRectangle(cornerRadius: 1).fill(Diseno.linea).frame(width: 2)
            }
    }
}
