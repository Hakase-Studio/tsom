// Writes every app icon size. Usage: see README.md.
import AppKit
typealias Draw = (Pal, Int, Opt) -> CGImage
func sized(_ px: Int) -> Opt { var o = Opt(); o.cols = 40; o.under = px >= 400 ? 0.2 : px >= 150 ? 0.4 : 0.55; return o }
let WHITE = hex(0xffffff)
/// One colour, for Android's themed icons.
let MONO = Pal(bg: hex(0), dot: WHITE, ink: WHITE, red: WHITE)
func drawing(_ name: String) -> Draw? {
  if let s = SOLIDS.first(where: { $0.0 == name })?.1 { return { p, px, o in renderSolid(s, p, px, o, mono: p.ink == WHITE ? WHITE : nil) } }
  return nil }
/// The icon at `px`, drawn large and scaled down when small, optionally on a rounded plate.
func icon(_ s: Draw, _ pal: Pal, _ px: Int, round: Double = 0) -> CGImage {
  let im = s(pal, max(1024, px), sized(px)); let g = ctx(px, px); g.interpolationQuality = .high
  let r = CGRect(x: 0, y: 0, width: px, height: px)
  if round > 0 { g.addPath(CGPath(roundedRect: r, cornerWidth: Double(px)*round, cornerHeight: Double(px)*round, transform: nil)); g.clip() }
  g.draw(im, in: r); return g.makeImage()! }
/// Android's adaptive layer: the 64 dp art centred in 108 dp.
func layer(_ s: Draw, _ pal: Pal, _ px: Int, dots: Bool) -> CGImage {
  var o = sized(px * 64 / 108); o.transparent = true; o.dots = dots
  let g = ctx(px, px); g.interpolationQuality = .high; let w = Double(px)*64/108, e = (Double(px)-w)/2
  g.draw(s(pal, 1024, o), in: CGRect(x: e, y: e, width: w, height: w)); return g.makeImage()! }
@main struct M { static func main() throws {
  let a = CommandLine.arguments, pal = PALS["paper"]!
  guard a.count >= 4, let s = drawing(a[1]) else { print("usage: make <hourglass|tsom> <app folder> <font> [preview.png]"); exit(1) }
  loadFont(a[3]); let res = a[2] + "/android/app/src/main/res/", fm = FileManager.default
  for (d, k) in [("mdpi", 1.0), ("hdpi", 1.5), ("xhdpi", 2), ("xxhdpi", 3), ("xxxhdpi", 4)] {
    let dir = res + "mipmap-" + d; try fm.createDirectory(atPath: dir, withIntermediateDirectories: true)
    save(icon(s, pal, Int(48*k), round: 0.2), dir + "/ic_launcher.png")
    save(layer(s, pal, Int(108*k), dots: true), dir + "/ic_launcher_foreground.png")
    save(layer(s, MONO, Int(108*k), dots: false), dir + "/ic_launcher_monochrome.png") }
  if a.count == 5 { save(icon(s, pal, 1024, round: 0.2), a[4]) }  // optional preview
} }
