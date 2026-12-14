// Rendert eine Banner-HTML-Datei per WebKit als PNG in doppelter Auflösung.
// Aufruf: swift render-banner.swift <eingabe.html> <ausgabe.png> <breite> <höhe>
import AppKit
import WebKit

let args = CommandLine.arguments
let input = URL(fileURLWithPath: args[1]), output = URL(fileURLWithPath: args[2])
let w = CGFloat(Double(args[3])!), h = CGFloat(Double(args[4])!)

final class Renderer: NSObject, WKNavigationDelegate {
    let web = WKWebView(frame: NSRect(x: 0, y: 0, width: w, height: h))
    func start() {
        web.setValue(false, forKey: "drawsBackground")
        web.navigationDelegate = self
        web.loadFileURL(input, allowingReadAccessTo: URL(fileURLWithPath: "/"))
    }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        // Schriften und Bilder fertig laden lassen
        webView.evaluateJavaScript("document.fonts.ready.then(()=>1)") { _, _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.snap() }
        }
    }
    func snap() {
        let cfg = WKSnapshotConfiguration()
        cfg.rect = NSRect(x: 0, y: 0, width: w, height: h)
        cfg.snapshotWidth = NSNumber(value: Double(w))   // in Punkten; auf dem Retina-Bildschirm wird das @2x
        web.takeSnapshot(with: cfg) { image, error in
            guard let image, let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
                print("Fehler: \(String(describing: error))"); exit(1)
            }
            let rep = NSBitmapImageRep(cgImage: cg)
            rep.size = NSSize(width: w, height: h)   // 144 dpi
            try! rep.representation(using: .png, properties: [:])!.write(to: output)
            print("\(output.path): \(cg.width)×\(cg.height)")
            exit(0)
        }
    }
}

let app = NSApplication.shared
let r = Renderer()
r.start()
app.run()
