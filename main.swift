import Cocoa
import WebKit

// Chats Flotante: barritas pegadas al borde izquierdo de la pantalla con los chats que están corriendo y los recientes.
// Solo se ve con la app de Claude al frente. Al pasar el puntero se abre la lista; un toque te lleva al chat.
// No pide permiso de Accesibilidad: lee los archivos de la app (uso.py) y abre los chats con su enlace claude://.

let claudeID = "com.anthropic.claudefordesktop"
let recursos = Bundle.main.resourcePath ?? "."

final class Panel: NSPanel { override var canBecomeKey: Bool { true } }
final class WebView: WKWebView { override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true } }

final class App: NSObject, NSApplicationDelegate, WKScriptMessageHandler, WKNavigationDelegate {
    var panel: Panel!, web: WebView!, fx: NSVisualEffectView!
    let cola = DispatchQueue(label: "chats.uso", qos: .utility)
    var visible = false, ocupado = false, ultimo = "", lista = false
    var tam = NSSize(width: 34, height: 90)
    // altura del centro, como fracción de la pantalla (se guarda al arrastrar)
    var altura: CGFloat = UserDefaults.standard.object(forKey: "altura") as? CGFloat ?? 0.5

    func applicationDidFinishLaunching(_ n: Notification) {
        panel = Panel(contentRect: marco(), styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView], backing: .buffered, defer: false)
        panel.level = .floating; panel.isOpaque = false; panel.backgroundColor = .clear; panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]; panel.hidesOnDeactivate = false; panel.alphaValue = 0
        fx = NSVisualEffectView(frame: NSRect(origin: .zero, size: tam))
        fx.material = .hudWindow; fx.blendingMode = .behindWindow; fx.state = .active; fx.appearance = NSAppearance(named: .darkAqua)
        fx.wantsLayer = true; fx.layer?.masksToBounds = true; fx.layer?.cornerRadius = 17; fx.layer?.cornerCurve = .continuous
        let cfg = WKWebViewConfiguration(); cfg.userContentController.add(self, name: "app")
        web = WebView(frame: fx.bounds, configuration: cfg)
        web.setValue(false, forKey: "drawsBackground"); web.autoresizingMask = [.width, .height]; web.navigationDelegate = self
        fx.addSubview(web); panel.contentView = fx
        fx.addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self, userInfo: nil))
        web.loadHTMLString((try? String(contentsOfFile: recursos + "/vista.html", encoding: .utf8)) ?? "", baseURL: nil)
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { _ in self.mostrar() }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { _ in self.panel.setFrame(self.marco(), display: true) }
        Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { _ in self.mostrar(); if self.visible { self.traer(["ya"]) } }
    }
    func webView(_ w: WKWebView, didFinish n: WKNavigation!) { lista = true; traer(["ya"]); mostrar(); probar() }

    // CHATS_PRUEBA=<carpeta>: abre la lista sola, guarda fotos de la ventana y se cierra
    func probar() {
        guard let dir = ProcessInfo.processInfo.environment["CHATS_PRUEBA"] else { return }
        let pasos = [("reposo", ""), ("se-cierra-sola", "abre(true)"), ("otra-vez", "abre(true)")]
        for (i, (nombre, js)) in pasos.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2 + Double(i) * 1.6) {
                self.web.evaluateJavaScript(js, completionHandler: nil)
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) {
                    self.web.takeSnapshot(with: nil) { img, _ in
                        if let t = img?.tiffRepresentation, let r = NSBitmapImageRep(data: t) { try? r.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(dir)/\(nombre).png")) }
                        print(nombre, self.panel.frame, "puntero", NSEvent.mouseLocation)
                        if i == pasos.count - 1 { exit(0) }
                    }
                }
            }
        }
    }

    @objc func mouseEntered(with e: NSEvent) { web.evaluateJavaScript("hov(true)", completionHandler: nil) }
    @objc func mouseExited(with e: NSEvent) {}
    // El aviso de salida del sistema se pierde cuando la ventana cambia de tamaño: mientras está abierta se mira el puntero.
    var vigia: Timer?
    func vigilar(_ abierta: Bool) {
        vigia?.invalidate(); vigia = nil
        if !abierta { return }
        var fuera = 0
        vigia = Timer.scheduledTimer(withTimeInterval: 0.15, repeats: true) { _ in
            fuera = NSMouseInRect(NSEvent.mouseLocation, self.panel.frame.insetBy(dx: -8, dy: -8), false) ? 0 : fuera + 1
            if fuera >= 3 { fuera = 0; self.web.evaluateJavaScript("hov(false)", completionHandler: nil) }
        }
    }

    func marco() -> NSRect {
        let v = (NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        let y = min(max(v.minY + v.height * altura - tam.height / 2, v.minY + 8), v.maxY - tam.height - 8)
        return NSRect(x: v.minX + 18, y: y, width: tam.width, height: tam.height)
    }

    func mostrar() {
        let f = NSWorkspace.shared.frontmostApplication
        let si = f?.bundleIdentifier == claudeID || f?.processIdentifier == ProcessInfo.processInfo.processIdentifier
        if si == visible { return }
        visible = si
        if si { panel.setFrame(marco(), display: true); panel.orderFrontRegardless(); traer(["ya"]) }
        NSAnimationContext.runAnimationGroup({ c in c.duration = si ? 0.16 : 0.08; panel.animator().alphaValue = si ? 1 : 0 },
                                             completionHandler: { if !self.visible { self.panel.orderOut(nil) } })
    }

    func traer(_ args: [String]) {
        if ocupado && args.first == "ya" { return }
        ocupado = true
        cola.async {
            let p = Process(), out = Pipe()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/python3"); p.arguments = [recursos + "/uso.py"] + args
            p.standardOutput = out
            var s = ""
            do { try p.run(); s = String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""; p.waitUntilExit() } catch { NSLog("uso.py: \(error)") }
            DispatchQueue.main.async {
                self.ocupado = false
                guard self.lista, p.terminationStatus == 0, !s.isEmpty, s != self.ultimo else { return }
                self.ultimo = s
                self.web.evaluateJavaScript("window.render(\(s))") { _, e in if let e = e { NSLog("vista: \(e)") } }
            }
        }
    }

    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        guard let b = m.body as? [String: Any], let t = b["t"] as? String else { return }
        let id = b["id"] as? String ?? ""
        switch t {
        case "size":
            tam = NSSize(width: CGFloat(truncating: b["w"] as? NSNumber ?? 34), height: CGFloat(truncating: b["h"] as? NSNumber ?? 90))
            fx.layer?.cornerRadius = CGFloat(truncating: b["r"] as? NSNumber ?? 17)
            NSAnimationContext.runAnimationGroup({ c in
                c.duration = 0.3; c.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.95, 0.25, 1)
                panel.animator().setFrame(marco(), display: true)
            }, completionHandler: { self.panel.invalidateShadow() })
        case "abrir" where id.hasPrefix("local_"):
            if let u = URL(string: "claude://claude.ai/epitaxy/\(id)") { NSLog("abrir \(id): \(NSWorkspace.shared.open(u))") }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { self.traer(["ya"]) }
        case "fijar" where id.hasPrefix("local_"): traer(["fijar", id])
        case "teclado": panel.makeKey()
        case "abierta": vigilar(b["v"] as? Bool ?? false)
        case "mover":
            let v = (NSScreen.main ?? NSScreen.screens[0]).visibleFrame
            altura = min(max(altura - CGFloat(truncating: b["dy"] as? NSNumber ?? 0) / v.height, 0.05), 0.95)
            UserDefaults.standard.set(Double(altura), forKey: "altura"); panel.setFrame(marco(), display: true)
        default: break
        }
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let del = App()
app.delegate = del
app.run()
