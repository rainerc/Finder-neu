// Baut Support/AppIcon.icns aus dem randlosen 1024er-PNG des Icons.
//
// Das Icon (Support/Icon/AppIcon.svg → Support/Icon/AppIcon-source-1024.png)
// füllt die ganze Fläche. Für macOS kommt es ins Apple-Raster: Körper 824 × 824
// bei 100/100 in 1024, mit Schlagschatten; so ist es im Dock so groß wie die
// anderen Programme. Daraus entstehen Support/Icon/AppIcon-1024.png und alle
// Größen des .iconset, iconutil packt sie zum .icns.
//
// Aufruf: swift scripts/make-icon.swift   (aus dem Projektordner)

import AppKit

let source = URL(fileURLWithPath: "Support/Icon/AppIcon-source-1024.png")
let outPNG = URL(fileURLWithPath: "Support/Icon/AppIcon-1024.png")
let outICNS = URL(fileURLWithPath: "Support/AppIcon.icns")

guard let data = try? Data(contentsOf: source),
      let rep = NSBitmapImageRep(data: data), let art = rep.cgImage else {
    fatalError("Quelle fehlt: \(source.path)")
}

/// Zeichnet das Icon im Apple-Raster in `size` × `size` Pixel.
func render(_ size: Int) -> Data {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                        bytesPerRow: 0, space: cs,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.interpolationQuality = .high
    let s = CGFloat(size) / 1024
    // Kleine Größen bekommen etwas mehr Fläche, sonst wird das Motiv zu winzig.
    let inset: CGFloat = size <= 32 ? 72 : 100
    let body = CGRect(x: inset * s, y: inset * s,
                      width: (1024 - 2 * inset) * s, height: (1024 - 2 * inset) * s)
    // Körper leicht nach oben, Schatten nach unten (wie bei Apples Icons).
    let lifted = body.offsetBy(dx: 0, dy: 6 * s)
    if size >= 64 {
        ctx.setShadow(offset: CGSize(width: 0, height: -10 * s), blur: 22 * s,
                      color: CGColor(gray: 0, alpha: 0.30))
    }
    ctx.draw(art, in: lifted)
    let img = ctx.makeImage()!
    return NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])!
}

let fm = FileManager.default
let iconset = fm.temporaryDirectory.appendingPathComponent("AppIcon.iconset")
try? fm.removeItem(at: iconset)
try fm.createDirectory(at: iconset, withIntermediateDirectories: true)

for base in [16, 32, 128, 256, 512] {
    try render(base).write(to: iconset.appendingPathComponent("icon_\(base)x\(base).png"))
    try render(base * 2).write(to: iconset.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
try render(1024).write(to: outPNG)

let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", "-o", outICNS.path, iconset.path]
try p.run(); p.waitUntilExit()
guard p.terminationStatus == 0 else { fatalError("iconutil fehlgeschlagen") }
try? fm.removeItem(at: iconset)
print("Geschrieben: \(outPNG.path), \(outICNS.path)")
