import SwiftUI

extension Color {
    init(rgb: Int) {
        self.init(red: Double(rgb >> 16 & 255) / 255,
                  green: Double(rgb >> 8 & 255) / 255,
                  blue: Double(rgb & 255) / 255)
    }
    static let kelp = Color(rgb: 0x144B46)
    static func adaptive(_ light: Int, _ dark: Int) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let n = appearance.bestMatch(from: [.darkAqua,.aqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat(n >> 16 & 255) / 255, green: CGFloat(n >> 8 & 255) / 255,
                           blue: CGFloat(n & 255) / 255, alpha: 1)
        })
    }
    static let tide = Color.adaptive(0x1C7765, 0x8CDBC3)
    static let accentSea = tide
    static let paper = Color(rgb: 0xF8F9F5)
    static let ink = Color(rgb: 0x163B39)
}

/// A drawn coastline. The horizon and the headlands track the window's proportions.
struct Seascape: View {
    var night = false
    var body: some View {
        Canvas { g, size in
            let w = size.width, h = size.height
            let horizon = h * (night ? 0.72 : 0.69)
            let x = w * (night ? 0.77 : 0.74)
            let y = horizon - h * (night ? 0.095 : 0.20)
            let r = min(w * 0.073, h * (night ? 0.072 : 0.147))
            func point(_ a: CGFloat, _ b: CGFloat) -> CGPoint { .init(x: a * w, y: b * h) }
            func gradient(_ top: Int, _ bottom: Int, _ from: CGFloat, _ to: CGFloat) -> GraphicsContext.Shading {
                .linearGradient(Gradient(colors: [Color(rgb: top), Color(rgb: bottom)]),
                                startPoint: CGPoint(x: 0, y: from), endPoint: CGPoint(x: 0, y: to))
            }
            func layer(_ start: (CGFloat,CGFloat), _ curves: [[CGFloat]], _ color: Int) {
                var p = Path()
                p.move(to: point(start.0, start.1))
                for c in curves {
                    p.addCurve(to: point(c[4],c[5]), control1: point(c[0],c[1]), control2: point(c[2],c[3]))
                }
                let edge = max(p.currentPoint?.y ?? h, horizon)
                p.addLine(to: .init(x: p.currentPoint?.x ?? 0, y: edge))
                p.addLine(to: .init(x: start.0 * w, y: edge))
                p.closeSubpath()
                g.fill(p, with: .color(Color(rgb: color)))
            }
            g.fill(Path(CGRect(origin: .zero, size: size)),
                   with: night ? gradient(0x0A242E,0x386364,0,horizon) : gradient(0xB8DEDB,0xFFE4BB,0,horizon))
            let center = CGPoint(x: x,y: y)
            let halo = Path(ellipseIn: CGRect(x: x-r*4,y:y-r*4,width:r*8,height:r*8))
            g.fill(halo, with: .radialGradient(Gradient(colors:[Color(rgb: 0xFFDA96).opacity(0.4),.clear]),
                                               center: center, startRadius: r, endRadius: r*4))
            g.fill(Path(ellipseIn: CGRect(x: x-r,y:y-r,width:r*2,height:r*2)),
                   with: .color(Color(rgb: night ? 0xFEE1A6 : 0xFFF6D5)))
            if night {
                for i in 1...68 {
                    let a = CGFloat((i*37) % 101)/101
                    let b = CGFloat((i*i*7) % 89)/140
                    let s = (CGFloat(i%4) + 2) / 3
                    g.fill(Path(ellipseIn: CGRect(x: a*w,y: b*h,width: s,height: s)), with: .color(.white.opacity(0.32)))
                }
            } else {
                for (dx,dy,scale) in [(0.60,0.30,1.0),(0.63,0.25,0.68),(0.65,0.34,0.54)] {
                    let a = dx*w, b = dy*h
                    var bird = Path()
                    bird.move(to: .init(x: a-7*scale,y: b))
                    bird.addQuadCurve(to: .init(x:a,y:b+3*scale),control:.init(x:a-3*scale,y:b))
                    bird.addQuadCurve(to: .init(x:a+7*scale,y:b-2*scale),control:.init(x:a+2*scale,y:b-scale))
                    g.stroke(bird,with:.color(.kelp.opacity(0.72)),lineWidth: 1.4*scale)
                }
            }
            layer((0,0.50), [[0.23,0.43,0.34,0.72,0.50,0.60],[0.59,0.48,0.63,0.69,0.77,0.68],
                             [0.87,0.66,0.95,0.44,1,0.48]], night ? 0x305558 : 0x8FC2B7)
            g.fill(Path(CGRect(x:0,y:horizon,width:w,height:h-horizon)),
                   with: night ? gradient(0x376261,0x102D36,horizon,h) : gradient(0x8BC6C2,0x3A9192,horizon,h))
            for i in 0..<38 {
                let v = CGFloat(i) / 38
                let length = r * (1.1 - v*0.66) * (0.5 + CGFloat(i*13%17) / 17)
                let offset = sin(CGFloat(i)*12.3) * r * (0.35+v)
                let rect = CGRect(x:x+offset-length/2, y:horizon+(h-horizon)*v, width:length, height:max(0.8,h*0.002))
                g.fill(Path(roundedRect:rect,cornerRadius:1),with:.color(Color(rgb:0xFFE6AF).opacity(0.65-0.5*v)))
            }
            layer((0,0.46), [[0.17,0.35,0.25,0.70,0.48,0.74],[0.52,0.74,0.57,0.79,0.63,0.80]], night ? 0x183E44 : 0x4D9691)
            layer((1,0.39), [[0.94,0.39,0.94,0.57,0.88,0.61],[0.84,0.62,0.83,0.73,0.78,0.75]], night ? 0x12373C : 0x276864)
            layer((1,0.56), [[0.94,0.59,0.92,0.81,0.79,0.89],[0.76,0.90,0.70,0.97,0.64,1]], night ? 0x0D2D34 : 0x124C4A)
            layer((0,0.63), [[0.18,0.61,0.22,0.86,0.34,0.87],[0.46,0.88,0.51,1,0.54,1]], night ? 0x0B2930 : 0x1C6866)
        }
        .accessibilityHidden(true)
    }
}
