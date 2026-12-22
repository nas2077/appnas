import XCTest

/// Le mosse vere di una persona: apre la pagina in Safari, mette l'icona sulla schermata Home, la apre e ritrova i suoi progressi.
/// Il salvataggio di prova ha qualche risposta: se l'app parte vuota al posto di «scene su» scrive «Ci sono … scene».
final class SchermataHome: XCTestCase {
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

    func haProgressi(_ app: XCUIApplication, attesa: TimeInterval) -> Bool {
        app.descendants(matching: .staticText).matching(NSPredicate(format: "label CONTAINS 'scene su'")).firstMatch.waitForExistence(timeout: attesa)
    }

    /// Una foto ogni 20 secondi finché non ci sono i progressi, e quanto ci ha messo.
    func aspetta(_ app: XCUIApplication, _ nome: String, _ massimo: TimeInterval) -> Bool {
        let inizio = Date(); var secondi: Int { Int(Date().timeIntervalSince(inizio)) }
        while Date().timeIntervalSince(inizio) < massimo {
            if haProgressi(app, attesa: 20) { print("PAROLE \(nome): progressi dopo \(secondi) s"); return true }
            scatta("\(nome)-dopo-\(secondi)s", app)
        }
        print("PAROLE \(nome): niente dopo \(secondi) s"); return false
    }

    func test1MettiSullaHome() throws {
        // una pagina che non c'entra niente: dice se il finto iPhone stesso è lento
        XCUIDevice.shared.system.open(URL(string: "https://example.com/")!); _ = safari.wait(for: .runningForeground, timeout: 30)
        let t = Date(), altra = safari.staticTexts["Example Domain"].firstMatch.waitForExistence(timeout: 120); print("PAROLE pagina qualsiasi: \(altra) dopo \(Int(Date().timeIntervalSince(t))) s"); scatta("0-pagina-qualsiasi")
        XCUIDevice.shared.system.open(URL(string: "https://secnas.pages.dev/#k=abcdefghijklmnopqrstuvwxyz")!)
        XCTAssertTrue(aspetta(safari, "1-safari", 150), "in Safari i progressi non arrivano"); scatta("1-safari")
        XCUIDevice.shared.system.open(URL(string: "https://appnas.pages.dev/")!)
        guard let installa = trova(safari, ["Installa"], [.link], attesa: 40) else { scatta("2-appnas", safari); return XCTFail("manca Installa") }
        scatta("2-appnas"); installa.tap()
        XCTAssertTrue(safari.staticTexts["Mettila tra le tue app"].firstMatch.waitForExistence(timeout: 30)); sleep(2); scatta("3-guida", safari)

        chiudiSuggerimenti()
        var condividi = trova(safari, ["ShareButton", "Condividi", "Share"])
        if condividi == nil { // barra compatta: Condividi sta dietro ai tre puntini
            var puntini: XCUIElement?
            for _ in 0..<6 where puntini == nil { chiudiSuggerimenti(); puntini = trova(safari, ["MoreMenuButton", "Altro", "More"], attesa: 4) }
            guard let altro = puntini else { scatta("4-puntini", safari); return XCTFail("non trovo i tre puntini") }
            altro.tap(); sleep(2); scatta("4-puntini", safari); condividi = trova(safari, ["ShareButton", "Condividi", "Share"], [.button, .cell, .menuItem])
        }
        guard let condividi else { return XCTFail("non trovo Condividi") }
        print("PAROLE condividi = \(condividi.label)"); condividi.tap(); sleep(3); scatta("5-condividi", safari)

        // iOS 26: la voce sta dietro all'ultimo tasto della riga delle azioni (actionGroupCell), non all'«Altro» della riga delle app.
        let nomi = ["Aggiungi alla schermata Home", "Aggiungi a schermata Home", "Aggiungi a Home", "Add to Home Screen"]
        let p = NSPredicate(format: "identifier == 'actionGroupCell' AND (label CONTAINS[c] 'altr' OR label CONTAINS[c] 'more')")
        var voce: XCUIElement?, aperto = false; let inizio = Date()
        while voce == nil && Date().timeIntervalSince(inizio) < 90 {
            voce = trova(safari, nomi, [.cell, .button], attesa: 1); if voce != nil { break }
            if !aperto { // il foglio può metterci diversi secondi a riempirsi
                if let altro = safari.cells.matching(p).allElementsBoundByIndex.last, altro.exists, altro.isHittable {
                    scatta("5a-pieno", safari); print("PAROLE mostra altro = \(altro.label)"); altro.tap(); aperto = true; sleep(3); scatta("5b-altro", safari)
                }
            } else {
                safari.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.85)).press(forDuration: 0.05, thenDragTo: safari.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.45))); sleep(1)
            }
        }
        scatta("6-voce", safari)
        guard let voce else { return XCTFail("non trovo «Aggiungi alla schermata Home»") }
        print("PAROLE voce = \(voce.label)"); voce.tap(); sleep(4)
        guard let ok = trova(safari, ["Aggiungi", "Add"], attesa: 40) else { scatta("7-aggiungi", safari); return XCTFail("non trovo Aggiungi") }
        scatta("7-aggiungi", safari)
        print("PAROLE aggiungi = \(ok.label)"); ok.tap()

        let icona = molla.icons["SecNas"].firstMatch
        XCTAssertTrue(icona.waitForExistence(timeout: 20), "l'icona non c'è"); sleep(8); scatta("8-home")
        icona.tap(); var bene = aspetta(web, "9-app", 150)
        if !bene { // resta bianca: chiusa e riaperta parte?
            web.terminate(); molla.activate(); sleep(2); icona.tap(); let dopo = aspetta(web, "9-riaperta", 100); print("PAROLE riaperta: \(dopo)"); bene = false
        }
        sleep(2); scatta("9-app", web)
        XCTAssertTrue(bene, "aperta dall'icona non trova i progressi")
        XCTAssertFalse(web.buttons["ShareButton"].exists, "si è aperta dentro Safari, non come app")
        sleep(25) // il tempo di salvarsi tutto per quando manca la rete
    }

    func test2SenzaRete() throws {
        web.terminate(); molla.activate(); molla.icons["SecNas"].firstMatch.tap()
        let bene = haProgressi(web, attesa: 40); scatta("10-senza-rete", web); XCTAssertTrue(bene, "senza rete non si apre con i progressi")
        guard let gioca = trova(web, ["Gioca"]) else { return XCTFail("manca Gioca") }
        gioca.tap(); guard let rispondi = web.buttons.matching(NSPredicate(format: "label == 'Rispondi' OR label == 'Entra nel capitolo'")).firstMatch as XCUIElement?, rispondi.waitForExistence(timeout: 20) else { scatta("11-gioco", web); return XCTFail("senza rete non si gioca") }
        sleep(1); scatta("11-gioco")
    }
}
