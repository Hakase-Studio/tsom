// Draws Tsom's app icon as ASCII art, the way Hakase Studio's sites draw
// their logos (website/src/scripts/ascii.ts): paint the mark, then turn each
// cell into a character, heavier the more of the cell it fills.
import AppKit

let RAMP = Array(" .:-=+*#%@")
struct Pal { let bg, dot, ink, red: CGColor }
func hex(_ v: Int) -> CGColor { CGColor(srgbRed: CGFloat(v>>16&255)/255, green: CGFloat(v>>8&255)/255, blue: CGFloat(v&255)/255, alpha: 1) }
let PALS: [String: Pal] = [
  "paper": Pal(bg: hex(0xF4ECD8), dot: hex(0xC9BB9C), ink: hex(0x2A2119), red: hex(0xB23A26)),
  "dark": Pal(bg: hex(0x161513), dot: hex(0x4A443B), ink: hex(0xEFE9DE), red: hex(0xE0705A))]
// Mask colours: ink = green channel, red = red channel, page = black.
let INK = CGColor(srgbRed: 0, green: 1, blue: 0, alpha: 1), RED = CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1), BG = CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!
func ctx(_ w: Int, _ h: Int) -> CGContext { CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w*4, space: sRGB, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)! }
func P(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
func rect(_ g: CGContext, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ c: CGColor) { g.setFillColor(c); g.fill(CGRect(x: x, y: y, width: w, height: h)) }
func rrect(_ g: CGContext, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double, _ c: CGColor) { g.setFillColor(c); g.addPath(CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r, transform: nil)); g.fillPath() }
func poly(_ g: CGContext, _ p: [CGPoint], _ c: CGColor) { g.setFillColor(c); g.addLines(between: p); g.closePath(); g.fillPath() }
func cross(_ g: CGContext, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ t: Double, _ c: CGColor) { rect(g, x-t/2, y, t, h, c); rect(g, x-w/2, y+h*0.27, w, t, c) }
// Cells: 40 columns by 24 rows over the 64-unit square, so edges land on whole characters.
let CX = 1.6, CY = 64.0/24
func cells(_ g: CGContext, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ c: CGColor) { rect(g, x*CX, y*CY, w*CX, h*CY, c) }
var font: CTFont!
func loadFont(_ path: String) { let d = CTFontManagerCreateFontDescriptorsFromURL(URL(fileURLWithPath: path) as CFURL) as! [CTFontDescriptor]; font = CTFontCreateWithFontDescriptor(d[0], 100, nil) }
func glyph(_ g: CGContext, _ ch: Character, _ cx: Double, _ cy: Double, _ size: Double, _ c: CGColor) { // y up
  let f = CTFontCreateCopyWithAttributes(font, size, nil, nil); var u = Array(String(ch).utf16), gl = [CGGlyph(0)]; CTFontGetGlyphsForCharacters(f, &u, &gl, 1)
  var adv = CGSize.zero; CTFontGetAdvancesForGlyphs(f, .horizontal, gl, &adv, 1)
  var pos = [P(cx - adv.width/2, cy - size*0.34)]; g.setFillColor(c); CTFontDrawGlyphs(f, gl, &pos, 1, g) }
/// A cell's rectangle on whole pixels, so neighbours meet without a seam.
func tile(_ cx: Double, _ cy: Double, _ cw: Double, _ ch: Double) -> CGRect {
  let x = (cx-cw/2).rounded(), y = (cy-ch/2).rounded(); return CGRect(x: x, y: y, width: (cx+cw/2).rounded()-x, height: (cy+ch/2).rounded()-y) }
struct Opt { var cols = 30, ratio = 1.65, fs = 0.94, zoom = 1.0, dots = true, transparent = false, under = 0.34 }
func render(_ scene: (CGContext) -> Void, _ pal: Pal, _ S: Int, _ o: Opt) -> CGImage {
  let K = 12, cols = o.cols, rows = Int((Double(cols)/o.ratio).rounded()), W = cols*K, H = rows*K
  let m = ctx(W, H); m.setFillColor(BG); m.fill(CGRect(x: 0, y: 0, width: W, height: H))
  m.translateBy(x: 0, y: CGFloat(H)); m.scaleBy(x: CGFloat(W)/64, y: -CGFloat(H)/64)
  m.translateBy(x: 32, y: 32); m.scaleBy(x: o.zoom, y: o.zoom); m.translateBy(x: -32, y: -32); scene(m)
  let px = m.data!.assumingMemoryBound(to: UInt8.self), bpr = m.bytesPerRow
  let g = ctx(S, S); if !o.transparent { g.setFillColor(pal.bg); g.fill(CGRect(x: 0, y: 0, width: S, height: S)) }
  let cw = Double(S)/Double(cols), ch = Double(S)/Double(rows)
  for r in 0..<rows { for k in 0..<cols {
    var ri = 0.0, gi = 0.0
    for j in 0..<K { for i in 0..<K { let q = (r*K+j)*bpr+(k*K+i)*4; ri += Double(px[q])/255; gi += Double(px[q+1])/255 } }
    let v = (ri+gi)/Double(K*K), cx = (Double(k)+0.5)*cw, cy = Double(S)-(Double(r)+0.5)*ch
    if v < 0.08 { let a = cx/Double(S)-0.5, b = cy/Double(S)-0.5; if o.dots && a*a+b*b < 0.2 { glyph(g, ".", cx, cy, ch*o.fs, pal.dot) }; continue }
    let col = ri > gi ? pal.red : pal.ink
    if v > 0.5 { // a soft fill behind heavy cells, so the shape holds at launcher size
      g.setFillColor(col.copy(alpha: o.under)!); g.fill(tile(cx, cy, cw, ch)) }
    glyph(g, RAMP[max(1, min(9, Int((pow(v, 0.7)*9).rounded())))], cx, cy, ch*o.fs, col)
  } }
  return g.makeImage()! }
func save(_ i: CGImage, _ p: String) { try! NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: p)) }
