import XCTest

/// Le mosse vere di una persona: apre la pagina in Safari, mette l'icona sulla schermata Home, la apre e ritrova i suoi progressi.
/// Il salvataggio di prova ha qualche risposta: se l'app parte vuota al posto di «scene su» scrive «Ci sono … scene».
final class SchermataHome: XCTestCase {
    struct Manca: Error { let cosa: String }

    let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
    let molla = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    let web = XCUIApplication(bundleIdentifier: "com.apple.webapp")
    let foto = "/tmp/schermata"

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
        apri("https://secnas.pages.dev/#k=abcdefghijklmnopqrstuvwxyz"); _ = safari.wait(for: .runningForeground, timeout: 30)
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
}
