import SwiftUI

/// Compact vector interpretation of the concept sheet in Design/Companion.
/// A static silhouette keeps the screen still throughout an eye break.
struct Companion: View {
    enum Pose { case idle, sip, lookout, stretch, peek, blink }
    var pose: Pose = .idle

    var body: some View {
        Canvas { g, size in
            let scale = min(size.width/120, size.height/100)
            g.translateBy(x: (size.width-120*scale)/2, y:(size.height-100*scale)/2)
            g.scaleBy(x: scale,y: scale)
            let orange = Color(rgb: 0xF49442), cream = Color(rgb: 0xFFE5BD)
            let rust = Color(rgb: 0xC55622), ink = Color(rgb: 0x123836)
            func oval(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ c: Color) {
                g.fill(Path(ellipseIn: CGRect(x: x, y: y, width: width, height: height)),with:.color(c))
            }
            func shape(_ points: [CGPoint], _ color: Color) {
                var p = Path()
                p.addLines(points)
                p.closeSubpath()
                g.fill(p, with: .color(color))
            }
            func line(_ from: CGPoint, _ control: CGPoint, _ to: CGPoint, _ color: Color, _ width: CGFloat) {
                var p = Path()
                p.move(to: from)
                p.addQuadCurve(to: to, control: control)
                g.stroke(p,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round))
            }
            func head(_ x: CGFloat, _ y: CGFloat) {
                for sign: CGFloat in [-1,1] {
                    shape([.init(x:x+sign*25,y:y-5), .init(x:x+sign*24,y:y-26), .init(x:x+sign*5,y:y-14)],orange)
                    if pose != .lookout {
                        shape([.init(x:x+sign*21,y:y-8), .init(x:x+sign*21,y:y-21), .init(x:x+sign*12,y:y-14)],cream)
                    }
                }
                oval(x-27,y-18,54,39,orange)
                for i in -1...1 { oval(x-1.65+CGFloat(i*6),y-17,3.3,i == 0 ? 10 : 7,rust) }
                guard pose != .lookout else { return }
                oval(x-11,y+6,22,15,cream)
                oval(x-2,y+5,4,3,ink)
                for s: CGFloat in [-1,1] {
                    if pose == .blink || pose == .stretch {
                        line(.init(x:x+s*7,y:y+2),.init(x:x+s*11,y:y-2),.init(x:x+s*14,y:y+2),ink,2)
                    } else { oval(x+s*10-2.2,y-2,4.4,5.5,ink) }
                    line(.init(x:x,y:y+7),.init(x:x+s*2,y:y+12),.init(x:x+s*5,y:y+9),ink,1.3)
                    for yOffset: CGFloat in [5,9] {
                        line(.init(x:x+s*17,y:y+yOffset),.init(x:x+s*22,y:y+yOffset-2),
                             .init(x:x+s*31,y:y+yOffset-1),cream,1.15)
                    }
                }
            }
            if pose == .peek {
                head(60,49)
                oval(34,63,17,12,cream); oval(69,63,17,12,cream)
                return
            }
            oval(9,88,102,9,Color.black.opacity(0.12))
            if pose == .stretch {
                line(.init(x:84,y:58),.init(x:120,y:4),.init(x:83,y:17),orange,13)
                oval(77,10,14,14,cream)
                line(.init(x:41,y:76),.init(x:79,y:38),.init(x:86,y:57),orange,28)
                line(.init(x:86,y:55),.init(x:88,y:69),.init(x:87,y:86),orange,14)
                line(.init(x:45,y:78),.init(x:31,y:87),.init(x:13,y:87),orange,11)
                oval(76,84,18,9,cream); oval(4,83,15,9,cream)
                head(32,55)
                return
            }
            line(.init(x:64,y:81),.init(x:116,y:99),.init(x:102,y:54),rust,20)
            oval(85,44,27,25,cream)
            oval(85,52,17,18,rust)
            oval(99,61,11,15,rust)
            oval(32,37,48,56,orange)
            if pose == .lookout {
                for i in 0...2 {
                    let y = CGFloat(57+i*9)
                    line(.init(x:42,y:y),.init(x:56,y:y-8),.init(x:70,y:y),rust,4)
                }
            } else {
                oval(43,41,23,34,cream)
                oval(35,83,18,10,cream); oval(55,83,18,10,cream)
            }
            head(54,29)
            if pose == .sip {
                g.fill(Path(roundedRect:CGRect(x:6,y:56,width:27,height:35),cornerRadius:5),with:.color(.white.opacity(0.9)))
                g.fill(Path(roundedRect:CGRect(x:9,y:66,width:21,height:22),cornerRadius:3),with:.color(Color(rgb:0x63C3CC)))
                oval(8,54,23,6,Color.white)
            }
        }
        .aspectRatio(1.2,contentMode:.fit)
        .accessibilityHidden(true)
    }
}
