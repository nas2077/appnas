import UIKit
import XCTest

/// Le mosse vere di una persona: apre la pagina in Safari, mette l'icona sulla schermata Home, la apre e ritrova i suoi progressi.
/// Il salvataggio di prova ha qualche risposta: se l'app parte vuota al posto di «scene su» scrive «Ci sono … scene».
final class SchermataHome: XCTestCase {
    struct Manca: Error { let cosa: String }

    let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
    let molla = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    let web = XCUIApplication(bundleIdentifier: "com.apple.webapp")
    let foto = "/tmp/schermata"
    let sito = ProcessInfo.processInfo.environment["SITO"] ?? "secnas.pages.dev" // un altro indirizzo per provare una versione non ancora pubblicata

    override func setUp() {
        continueAfterFailure = false
        try? FileManager.default.createDirectory(atPath: foto, withIntermediateDirectories: true)
    }

    func scatta(_ nome: String, _ app: XCUIApplication? = nil) {
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(foto)/\(nome).png"))
        if let app { try? app.debugDescription.write(toFile: "\(foto)/\(nome).txt", atomically: true, encoding: .utf8) }
    }

    func apri(_ indirizzo: String) { XCUIDevice.shared.system.open(URL(string: indirizzo)!) }

    /// Il primo elemento toccabile con una di queste scritte (o identificatori).
    func trova(_ app: XCUIApplication, _ frasi: [String], _ tipi: [XCUIElement.ElementType] = [.button], attesa: TimeInterval = 8) -> XCUIElement? {
        let p = NSCompoundPredicate(orPredicateWithSubpredicates: frasi.map { NSPredicate(format: "label ==[c] %@ OR identifier ==[c] %@", $0, $0) })
        let fine = Date().addingTimeInterval(attesa)
        repeat {
            for t in tipi {
                let q = app.descendants(matching: t).matching(p)
                for i in 0..<min(q.count, 5) { let e = q.element(boundBy: i); if e.exists && e.isHittable { return e } }
            }
            usleep(400_000)
        } while Date() < fine
        return nil
    }

    /// Su un iPhone appena acceso Safari mostra dei suggerimenti in un fumetto: si chiudono con la loro X.
    func chiudiSuggerimenti() {
        for giro in 0..<5 {
            guard safari.popovers.firstMatch.exists || safari.otherElements["TipView"].firstMatch.exists else { return }
            let x = safari.buttons["xmark.circle.fill"].firstMatch
            if giro < 3, x.exists { x.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap() } else { safari.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.3)).tap() }
            sleep(2)
        }
    }

    /// Aspetta una scritta, con una foto a ogni giro finché non c'è, e dice quanto ci ha messo.
    func aspetta(_ app: XCUIApplication, _ testo: String, _ nome: String, _ massimo: TimeInterval) -> Bool {
        let inizio = Date()
        let q = app.descendants(matching: .staticText).matching(NSPredicate(format: "label CONTAINS %@", testo))
        while Date().timeIntervalSince(inizio) < massimo {
            let c = q.firstMatch.waitForExistence(timeout: 20), s = Int(Date().timeIntervalSince(inizio))
            if c { print("PAROLE \(nome): pronta dopo \(s) s"); return true }
            scatta("\(nome)-bianca-\(s)s", app)
        }
        print("PAROLE \(nome): niente dopo \(Int(Date().timeIntervalSince(inizio))) s")
        return false
    }

    /// Apre l'icona come farebbe una persona: se resta bianca la chiude e la riapre.
    func apriIcona(_ icona: String, _ testo: String, _ nome: String) -> Bool {
        molla.icons[icona].firstMatch.tap()
        if aspetta(web, testo, nome, 60) { return true }
        web.terminate(); molla.activate(); sleep(2)
        molla.icons[icona].firstMatch.tap()
        return aspetta(web, testo, nome + "-riaperta", 90)
    }

    /// Dalla pagina aperta in Safari all'icona: Condividi, Visualizza altro, Aggiungi alla schermata Home, Aggiungi.
    func mettiSullaHome(_ icona: String, _ n: String) throws {
        chiudiSuggerimenti()
        var condividi = trova(safari, ["ShareButton", "Condividi", "Share"])
        if condividi == nil { // barra compatta: Condividi sta dentro il menu della pagina (tre puntini su iOS 26, lineette accanto all'indirizzo su iOS 27)
            var menu: XCUIElement?
            for _ in 0..<6 where menu == nil { chiudiSuggerimenti(); menu = trova(safari, ["MoreMenuButton", "Altro", "More"], attesa: 4) }
            guard let menu else { scatta(n + "4-menu", safari); throw Manca(cosa: "il menu della pagina") }
            print("PAROLE menu = \(menu.label)"); menu.tap(); sleep(2); scatta(n + "4-menu", safari)
            condividi = trova(safari, ["ShareButton", "Condividi", "Share"], [.button, .cell, .menuItem])
        }
        guard let condividi else { throw Manca(cosa: "Condividi") }
        print("PAROLE condividi = \(condividi.label)"); condividi.tap(); sleep(3); scatta(n + "5-condividi", safari)

        // la voce sta dietro all'ultimo tasto della riga delle azioni (actionGroupCell), non all'«Altro» della riga delle app
        let nomi = ["Aggiungi alla schermata Home", "Aggiungi a schermata Home", "Aggiungi a Home", "Add to Home Screen"]
        let p = NSPredicate(format: "identifier == 'actionGroupCell' AND (label CONTAINS[c] 'altr' OR label CONTAINS[c] 'more')")
        var voce: XCUIElement?, aperto = false; let inizio = Date()
        while voce == nil && Date().timeIntervalSince(inizio) < 90 {
            voce = trova(safari, nomi, [.cell, .button], attesa: 1); if voce != nil { break }
            if !aperto { // il foglio può metterci diversi secondi a riempirsi
                if let altro = safari.cells.matching(p).allElementsBoundByIndex.last, altro.exists, altro.isHittable {
                    scatta(n + "5a-pieno", safari); print("PAROLE mostra altro = \(altro.label)"); altro.tap(); aperto = true; sleep(3)
                }
            } else {
                safari.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.85)).press(forDuration: 0.05, thenDragTo: safari.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.45))); sleep(1)
            }
        }
        scatta(n + "6-voce", safari)
        guard let voce else { throw Manca(cosa: "«Aggiungi alla schermata Home»") }
        print("PAROLE voce = \(voce.label)"); voce.tap(); sleep(4)
        guard let ok = trova(safari, ["Aggiungi", "Add"], attesa: 40) else { scatta(n + "7-aggiungi", safari); throw Manca(cosa: "Aggiungi") }
        for _ in 0..<60 where !ok.isEnabled { usleep(500_000) } // si accende quando Safari ha letto nome e indirizzo
        sleep(1); scatta(n + "7-aggiungi", safari)
        print("PAROLE aggiungi = \(ok.label)"); ok.tap()
        guard molla.icons[icona].firstMatch.waitForExistence(timeout: 30) else { scatta(n + "8-home", molla); throw Manca(cosa: "l'icona \(icona)") }
        sleep(8); scatta(n + "8-home")
    }

    /// Confronto: lo stesso giro con un sito che non c'entra niente. Se resta bianco anche lui, è il finto iPhone.
    func test0Confronto() throws {
        apri("https://example.com/"); _ = safari.wait(for: .runningForeground, timeout: 30)
        XCTAssertTrue(aspetta(safari, "Learn more", "0-confronto-safari", 120), "neanche example.com si apre in Safari")
        try mettiSullaHome("Example Domain", "0-")
        let bene = apriIcona("Example Domain", "Learn more", "0-confronto-app"); scatta("0-9-app", web); web.terminate()
        XCTAssertTrue(bene, "neanche example.com si apre dall'icona")
    }

    func test1MettiSullaHome() throws {
        apri("https://\(sito)/#k=abcdefghijklmnopqrstuvwxyz"); _ = safari.wait(for: .runningForeground, timeout: 30)
        XCTAssertTrue(aspetta(safari, "scene su", "1-safari", 120), "in Safari i progressi non arrivano"); scatta("1-safari")
        // il tasto in cima alla Home: si deve poter toccare senza scorrere
        guard let metti = trova(safari, ["Mettila tra le tue app"], [.link], attesa: 20) else { scatta("2-tasto", safari); throw Manca(cosa: "il tasto «Mettila tra le tue app»") }
        metti.tap()
        XCTAssertTrue(aspetta(safari, "Quattro tocchi", "3-guida", 40), "la guida non si apre"); sleep(2); scatta("3-guida", safari)
        try mettiSullaHome("SecNas", "")
        let bene = apriIcona("SecNas", "scene su", "9-app"); sleep(2); scatta("9-app", web); sleep(5); scatta("9-app-dopo") // la seconda dice se lo schermo si ridisegna da solo
        XCTAssertTrue(bene, "aperta dall'icona non trova i progressi")
        XCTAssertFalse(web.buttons["ShareButton"].exists, "si è aperta dentro Safari, non come app")
        guard let salva = trova(web, ["Salva"], [.link, .button]) else { throw Manca(cosa: "Salva") }
        salva.tap() // l'app lo dice da sola quando ha messo via tutto per quando manca la rete
        XCTAssertTrue(aspetta(web, "Pronta anche senza rete", "9b-salva", 120), "non mette via tutto per quando manca la rete"); scatta("9b-salva", web)
    }

    func test2SenzaRete() throws {
        web.terminate(); molla.activate()
        let bene = apriIcona("SecNas", "scene su", "10-senza-rete"); scatta("10-senza-rete", web); XCTAssertTrue(bene, "senza rete non si apre con i progressi")
        guard let gioca = trova(web, ["Gioca"]) else { throw Manca(cosa: "Gioca") }
        gioca.tap()
        let rispondi = web.buttons.matching(NSPredicate(format: "label == 'Rispondi' OR label == 'Entra nel capitolo'")).firstMatch
        XCTAssertTrue(rispondi.waitForExistence(timeout: 20), "senza rete non si gioca"); sleep(1); scatta("11-gioco")
    }

    // Dall'icona si deve comportare come un'app, non come una pagina.

    /// Foto fatte mentre il dito tiene ancora: il gesto occupa il filo principale, queste vanno su un altro.
    @objc func scattaMentreTiene(_ nome: String) { for i in 1...6 { usleep(500_000); scatta("\(nome)-\(i)") } }

    /// La parte di mezzo della foto in piccolo e in grigio, senza l'orologio, la barra in basso e il bordo dove passa la lineetta dello scorrimento.
    func grigi(_ nome: String) -> [UInt8] {
        guard let i = UIImage(contentsOfFile: "\(foto)/\(nome).png")?.cgImage else { return [] }
        let l = CGFloat(i.width), h = CGFloat(i.height)
        guard let p = i.cropping(to: CGRect(x: l * 0.02, y: h * 0.09, width: l * 0.9, height: h * 0.66)) else { return [] }
        var v = [UInt8](repeating: 0, count: 90 * 144)
        v.withUnsafeMutableBytes { m in
            let c = CGContext(data: m.baseAddress, width: 90, height: 144, bitsPerComponent: 8, bytesPerRow: 90, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
            c?.draw(p, in: CGRect(x: 0, y: 0, width: 90, height: 144))
        }
        return v
    }

    func uguali(_ a: String, _ b: String) -> Bool {
        let x = grigi(a), y = grigi(b)
        guard !x.isEmpty, x.count == y.count else { print("PAROLE foto \(a) o \(b): manca"); return false }
        let n = zip(x, y).filter { abs(Int($0) - Int($1)) > 24 }.count
        if n > 0 { print("PAROLE foto \(a) e \(b): \(n) punti diversi su \(x.count)") }
        return n < x.count / 200
    }

    /// Trascina in verticale e tiene fermo il dito alla fine: vero se intanto la pagina è rimasta al suo posto.
    func resta(da: CGFloat, a: CGFloat, _ nome: String) -> Bool {
        scatta(nome)
        let qui = web.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: da)), la = web.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: a))
        performSelector(inBackground: #selector(scattaMentreTiene(_:)), with: nome)
        qui.press(forDuration: 0.05, thenDragTo: la, withVelocity: .default, thenHoldForDuration: 3)
        sleep(4)
        return !(1...6).contains { !uguali(nome, "\(nome)-\($0)") }
    }

    /// Dopo aver tenuto premuto: è uscito un menu con una di queste voci?
    func esce(_ voci: [String]) -> Bool {
        web.descendants(matching: .any).matching(NSPredicate(format: "label IN %@", voci)).firstMatch.waitForExistence(timeout: 3)
    }

    func test3ComeUnApp() throws {
        var male: [String] = []
        func esito(_ cosa: String, _ bene: Bool) { print("PAROLE dito, \(cosa): \(bene ? "bene" : "MALE")"); if !bene { male.append(cosa) } }
        func daCapo() -> Bool { web.terminate(); molla.activate(); sleep(1); let ok = apriIcona("SecNas", "scene su", "12-app"); sleep(3); return ok }

        XCTAssertTrue(daCapo(), "non si apre dall'icona")
        for nome in ["Forza", "Gioca"] {
            guard let tasto = trova(web, [nome], [.link]) ?? trova(web, [nome]) else { throw Manca(cosa: nome) }
            tasto.press(forDuration: 1.6); let menu = esce(["Copia link", "Copy Link", "Apri", "Open"]); scatta("12-premuto-\(nome)", web)
            esito("tenere premuto \(nome) non fa uscire il menu dei link", !menu)
            if menu { _ = daCapo() }
        }
        let scritta = web.staticTexts.matching(NSPredicate(format: "label CONTAINS 'scene su'")).firstMatch
        scritta.press(forDuration: 1.6); let scelta = esce(["Copia", "Copy", "Cerca", "Traduci"]); scatta("12-premuta-scritta", web)
        esito("tenere premuta una scritta non la seleziona", !scelta); _ = daCapo()

        esito("tirata giù dalla cima la pagina resta ferma", resta(da: 0.25, a: 0.7, "13-cima"))
        esito("trascinare la barra in basso non fa scorrere la pagina", resta(da: 0.92, a: 0.45, "13-barra")); _ = daCapo()
        web.swipeUp(); sleep(2); scatta("14-a-meta")
        for _ in 0..<9 { web.swipeUp(velocity: .fast) }
        sleep(2); esito("tirata su dal fondo la pagina resta ferma", resta(da: 0.65, a: 0.25, "14-fondo")); _ = daCapo()

        scatta("15-prima"); web.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.3)).doubleTap(); sleep(2); scatta("15-due-tocchi")
        esito("due tocchi non ingrandiscono", uguali("15-prima", "15-due-tocchi"))
        web.pinch(withScale: 2.5, velocity: 2); sleep(2); scatta("15-due-dita")
        esito("due dita non ingrandiscono", uguali("15-prima", "15-due-dita")); _ = daCapo()

        for nome in ["Forza", "Sigle"] { (trova(web, [nome], [.link]) ?? trova(web, [nome]))?.tap(); sleep(2) }
        scatta("16-sigle")
        web.coordinate(withNormalizedOffset: .init(dx: 0.002, dy: 0.5)).press(forDuration: 0.05, thenDragTo: web.coordinate(withNormalizedOffset: .init(dx: 0.9, dy: 0.5)))
        sleep(3); scatta("16-dal-bordo"); esito("strisciare dal bordo non torna alla schermata di prima", uguali("16-sigle", "16-dal-bordo")); _ = daCapo()

        // il testo inglese invece si deve poter tenere premuto: da lì l'iPhone lo traduce
        trova(web, ["Gioca"])?.tap(); sleep(2); trova(web, ["Entra nel capitolo"], attesa: 3)?.tap(); sleep(2)
        let scena = web.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "(?s).{50,}")).firstMatch
        if scena.waitForExistence(timeout: 10) { scena.press(forDuration: 1.6); esito("il testo della scena si può copiare e tradurre", esce(["Copia", "Copy", "Traduci", "Translate"])) } else { esito("la scena si apre", false) }
        scatta("17-scena", web)
        XCTAssertTrue(male.isEmpty, "sembra ancora un sito: " + male.joined(separator: "; "))
    }

    /// Si scrive con la tastiera: la casella resta in vista, la pagina non si ingrandisce, e quando la tastiera se ne va le barre tornano al loro posto.
    /// Il salvataggio di prova ha 60 scene già scadute che il gioco fa scrivere a memoria (qui se ne consuma una a corsa).
    func test4Tastiera() throws {
        var male: [String] = []
        func esito(_ cosa: String, _ bene: Bool) { print("PAROLE tastiera, \(cosa): \(bene ? "bene" : "MALE")"); if !bene { male.append(cosa) } }
        func tasto(_ nome: String) throws -> XCUIElement { if let t = trova(web, [nome], [.link]) ?? trova(web, [nome]) { return t }; scatta("18-manca-\(nome)", web); throw Manca(cosa: nome) }
        func stessoPosto(_ a: CGRect, _ b: CGRect) -> Bool { abs(a.minY - b.minY) < 2 && abs(a.minX - b.minX) < 2 && abs(a.width - b.width) < 2 }
        let tastiera = web.keyboards.firstMatch, casella = web.textFields.firstMatch
        func sopra() -> Bool { tastiera.exists && casella.frame.minY > 50 && casella.frame.maxY <= tastiera.frame.minY && casella.frame.minX >= 0 }

        web.terminate(); molla.activate(); sleep(1); XCTAssertTrue(apriIcona("SecNas", "scene su", "18-app"), "non si apre dall'icona")
        try tasto("Salva").tap(); XCTAssertTrue(casella.waitForExistence(timeout: 20), "manca la casella del codice"); sleep(1)
        let barra = try tasto("Gioca").frame; scatta("18-salva"); casella.tap(); sleep(2); scatta("18-tastiera", web)
        esito("nel codice la casella resta in vista", sopra()); casella.typeText("tastieradellaprovadelfinto"); sleep(1); scatta("18-scritto")
        if let collega = trova(web, ["Collega"], attesa: 3) { collega.tap() } else { print("PAROLE tastiera, il tasto Collega sta sotto la tastiera"); casella.typeText("\n") }
        sleep(8); scatta("18-collegato", web)
        if tastiera.exists { print("PAROLE tastiera, resta aperta dopo Collega"); trova(web, ["Fine", "Done"], [.button], attesa: 3)?.tap(); sleep(2); scatta("18-chiusa", web) }
        esito("chiusa la tastiera la barra in basso torna al suo posto", stessoPosto(barra, try tasto("Gioca").frame))

        try tasto("Gioca").tap(); sleep(2); guard let via = trova(web, ["Gioca"], [.button]) else { throw Manca(cosa: "il tasto Gioca") }; via.tap()
        XCTAssertTrue(casella.waitForExistence(timeout: 20), "la risposta da scrivere non arriva"); sleep(1); scatta("19-domanda", web)
        let esci = try tasto("Esci").frame; casella.tap(); sleep(2); scatta("19-tastiera", web); esito("nel gioco la casella resta in vista", sopra())
        casella.typeText("risk"); sleep(1); scatta("19-scritto"); casella.typeText("\n"); sleep(3); scatta("19-risposta", web)
        esito("la risposta scritta arriva", !casella.exists); esito("la tastiera se ne va da sola", !tastiera.exists)
        esito("la barra in alto torna al suo posto", stessoPosto(esci, try tasto("Esci").frame))
        XCTAssertTrue(male.isEmpty, "con la tastiera qualcosa non va: " + male.joined(separator: "; "))
    }
}
