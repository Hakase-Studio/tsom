// Depth for the icon: the same cells and characters, but each cell also knows
// which face of the shape it shows, and each face has its own colour and weight.
// Shared with Hearken's tools/icon; only the drawing differs.
import AppKit
enum Face: Int { case page = 0, front, side, sand }
struct Tone { let a: Int, b: Int, weight: Double }  // colour top left, colour bottom right, heaviest character
let TONES: [Face: Tone] = [
  .front: Tone(a: 0x43352A, b: 0x1E1711, weight: 1),
  .side: Tone(a: 0xBFA67F, b: 0xAE946C, weight: 0.6),
  .sand: Tone(a: 0xCB452D, b: 0xA93421, weight: 1)]
func mix(_ a: Int, _ b: Int, _ t: Double) -> CGColor {
  func c(_ s: Int) -> CGFloat { let x = Double(a>>s&255), y = Double(b>>s&255); return CGFloat((x+(y-x)*t)/255) }
  return CGColor(srgbRed: c(16), green: c(8), blue: c(0), alpha: 1) }
typealias Put = (CGPath, Face, CGPath?) -> Void
func R(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CGRect { CGRect(x: x*CX, y: y*CY, width: w*CX, height: h*CY) }
func moved(_ p: CGPath, _ c: Double, _ r: Double) -> CGPath { var t = CGAffineTransform(translationX: c*CX, y: r*CY); return p.copy(using: &t)! }
func extrude(_ put: Put, _ p: CGPath, _ c: Double, _ r: Double, _ f: Face) { for i in stride(from: 12.0, through: 1, by: -1) { put(moved(p, c*i/12, r*i/12), f, nil) } }
/// A path through cell coordinates.
func cellPoly(_ pts: [(Double, Double)]) -> CGPath {
  let p = CGMutablePath(); p.addLines(between: pts.map { P($0.0*CX, $0.1*CY) }); p.closeSubpath(); return p }
/// The hourglass: two caps and a glass pinched at the middle, in ink, with
/// coral sand, most of it already run through.
func hourglass(_ put: Put) {
  let capT = CGPath(roundedRect: R(9, 2, 22, 2), cornerWidth: 2, cornerHeight: 2, transform: nil)
  let capB = CGPath(roundedRect: R(9, 20, 22, 2), cornerWidth: 2, cornerHeight: 2, transform: nil)
  let glass = cellPoly([(11.5, 4), (28.5, 4), (21, 12), (28.5, 20), (11.5, 20), (19, 12)])
  let frame = capT.union(capB).union(glass)
  extrude(put, frame, 2, 1, .side); put(frame, .front, nil)
  // Sand: a little left above, a thin stream, the rest piled below.
  put(cellPoly([(16.5, 9), (23.5, 9), (20, 12.4)]), .sand, nil)
  put(CGPath(rect: R(19.5, 12, 1, 4), transform: nil), .sand, nil)
  put(cellPoly([(13.5, 19.2), (26.5, 19.2), (20, 14.8)]), .sand, nil)
}
/// A stroke through cell coordinates, `w` units thick.
func cellLine(_ pts: [(Double, Double)], _ w: Double, cap: CGLineCap = .butt) -> CGPath {
  let p = CGMutablePath(); p.addLines(between: pts.map { P($0.0*CX, $0.1*CY) })
  return p.copy(strokingWithWidth: w, lineCap: cap, lineJoin: .miter, miterLimit: 10) }
/// צוֹם, right to left: tsadi, vav with the holam dot, final mem. Block
/// letters on the cell grid; the holam dot is the one coral mark.
func tsom(_ put: Put) {
  // Final mem: a closed square with a squared top left corner.
  let mem = CGPath(roundedRect: R(4, 7, 11, 13), cornerWidth: 2.5, cornerHeight: 2.5, transform: nil)
    .union(CGPath(rect: R(4, 7, 3, 3), transform: nil))
    .subtracting(CGPath(roundedRect: R(7, 9, 5, 9), cornerWidth: 1, cornerHeight: 1, transform: nil))
  // Vav: a stem with a short head to the left.
  let vav = CGPath(rect: R(19.5, 7, 3, 13), transform: nil)
    .union(CGPath(roundedRect: R(17.5, 7, 5, 2), cornerWidth: 1, cornerHeight: 1, transform: nil))
  // Tsadi: a heavy diagonal from the top left to the base, a short arm on
  // the right that bends into it, and the base.
  let tsadi = cellLine([(27, 7), (34.5, 18.5)], 5.8)
    .union(cellLine([(34.8, 7), (34.8, 9.6), (32.2, 11.8)], 4.4))
    .union(CGPath(rect: R(25.5, 18, 11.5, 2), transform: nil))
    .intersection(CGPath(rect: R(25, 7, 13, 13), transform: nil))
  let word = mem.union(vav).union(tsadi)
  extrude(put, word, 2, 1, .side); put(word, .front, nil)
  let dot = CGPath(ellipseIn: R(19.5, 3.4, 3, 2.2), transform: nil)
  extrude(put, dot, 2, 1, .side); put(dot, .sand, nil)
}
let SOLIDS: [(String, (Put) -> Void)] = [("hourglass", hourglass), ("tsom", tsom)]
func renderSolid(_ scene: (Put) -> Void, _ pal: Pal, _ S: Int, _ o: Opt, mono: CGColor? = nil) -> CGImage {
  let K = 12, cols = o.cols, rows = Int((Double(cols)/o.ratio).rounded()), W = cols*K, H = rows*K
  let m = ctx(W, H); m.setShouldAntialias(false); m.setFillColor(BG); m.fill(CGRect(x: 0, y: 0, width: W, height: H))
  m.translateBy(x: 0, y: CGFloat(H)); m.scaleBy(x: CGFloat(W)/64, y: -CGFloat(H)/64)
  scene { p, f, clip in m.saveGState(); if let c = clip { m.addPath(c); m.clip() }
    m.setFillColor(CGColor(srgbRed: CGFloat(f.rawValue*30)/255, green: 0, blue: 0, alpha: 1)); m.addPath(p); m.fillPath(); m.restoreGState() }
  let px = m.data!.assumingMemoryBound(to: UInt8.self), bpr = m.bytesPerRow
  let g = ctx(S, S); if !o.transparent { g.setFillColor(pal.bg); g.fill(CGRect(x: 0, y: 0, width: S, height: S)) }
  let cw = Double(S)/Double(cols), ch = Double(S)/Double(rows)
  for r in 0..<rows { for k in 0..<cols {
    var n = [Int](repeating: 0, count: 8)
    for j in 0..<K { for i in 0..<K { n[min(7, (Int(px[(r*K+j)*bpr+(k*K+i)*4])+15)/30)] += 1 } }
    let full = Double(K*K), v = 1-Double(n[0])/full, cx = (Double(k)+0.5)*cw, cy = Double(S)-(Double(r)+0.5)*ch
    if v < 0.12 { let a = cx/Double(S)-0.5, b = cy/Double(S)-0.5; if o.dots && a*a+b*b < 0.2 { glyph(g, ".", cx, cy, ch*o.fs, pal.dot) }; continue }
    let f = Face(rawValue: (1..<8).max { n[$0] < n[$1] }!)!, t = TONES[f]!
    let col = mono?.copy(alpha: f == .side ? 0.45 : 1) ?? mix(t.a, t.b, (Double(k)/Double(cols)+Double(r)/Double(rows))/2)
    if v > 0.5 { g.setFillColor(col.copy(alpha: o.under*col.alpha)!); g.fill(tile(cx, cy, cw, ch)) }
    glyph(g, RAMP[max(1, min(9, Int((pow(v, 0.7)*t.weight*9).rounded())))], cx, cy, ch*o.fs, col)
  } }
  return g.makeImage()! }
