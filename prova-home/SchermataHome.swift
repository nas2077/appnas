import UIKit
import XCTest

/// Le mosse vere di una persona: apre la pagina in Safari, mette l'icona sulla schermata Home, la apre e ritrova i suoi progressi.
/// Il salvataggio di prova ha qualche risposta: se l'app parte vuota al posto di «scene su» c'è la copertina, con «Parti da zero».
final class SchermataHome: XCTestCase {
    struct Manca: Error { let cosa: String }

    let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
    let molla = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    let web = XCUIApplication(bundleIdentifier: "com.apple.webapp")
    let foto = "/tmp/schermata"
    let finale = ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 27 ? "a" : "o" // ogni iPhone finto ha i suoi salvataggi: quello che sbaglia uno cambierebbe le domande dell'altro
    let sito = ProcessInfo.processInfo.environment["SITO"] ?? "secnas.pages.dev" // un altro indirizzo per provare una versione non ancora pubblicata

    override func setUp() {
        continueAfterFailure = false
        try? FileManager.default.createDirectory(atPath: foto, withIntermediateDirectories: true)
    }

    /// Su iOS 27 XCTest a volte non si accorge che l'app è chiusa: aspetta un minuto, si arrende e la prova finisce lì, segnata come riuscita. Perciò ognuna dice quando è in fondo, e prova.sh dà rosso a chi non l'ha detto.
    func inFondo(_ prova: String = #function) { print("PAROLE in fondo: \(prova.prefix(while: { $0 != "(" }))") }

    func scatta(_ nome: String, _ app: XCUIApplication? = nil) {
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(foto)/\(nome).png"))
        if let app { try? app.debugDescription.write(toFile: "\(foto)/\(nome).txt", atomically: true, encoding: .utf8) }
    }

    /// Su iOS 27 l'app a volte si è già chiusa da sola: chiuderla di nuovo non deve far fallire la prova, e nemmeno finirla qui facendola sembrare riuscita.
    func chiudi() {
        continueAfterFailure = true; defer { continueAfterFailure = false }
        let o = XCTExpectedFailure.Options(); o.isStrict = false
        XCTExpectFailure("già chiusa", options: o) { web.terminate() }
    }

    /// Mentre un foglio sta ancora salendo XCTest non sa dire se un tasto si può toccare, e fermerebbe la prova: qui vale «non ancora», e si riguarda dopo.
    func toccabile(_ e: XCUIElement) -> Bool {
        continueAfterFailure = true; defer { continueAfterFailure = false }
        let o = XCTExpectedFailure.Options(); o.isStrict = false
        var si = false
        XCTExpectFailure("si sta ancora muovendo", options: o) { si = e.exists && e.isHittable }
        return si
    }

    func apri(_ indirizzo: String) { XCUIDevice.shared.system.open(URL(string: indirizzo)!) }

    /// Il primo elemento toccabile con una di queste scritte (o identificatori).
    func trova(_ app: XCUIApplication, _ frasi: [String], _ tipi: [XCUIElement.ElementType] = [.button], attesa: TimeInterval = 8) -> XCUIElement? {
        let p = NSCompoundPredicate(orPredicateWithSubpredicates: frasi.map { NSPredicate(format: "label ==[c] %@ OR identifier ==[c] %@", $0, $0) })
        let fine = Date().addingTimeInterval(attesa)
        repeat {
            for t in tipi {
                let q = app.descendants(matching: t).matching(p)
                for i in 0..<min(q.count, 5) { let e = q.element(boundBy: i); if toccabile(e) { return e } }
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
        chiudi(); molla.activate(); sleep(2)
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
                if let altro = safari.cells.matching(p).allElementsBoundByIndex.last, toccabile(altro) {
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
        let bene = apriIcona("Example Domain", "Learn more", "0-confronto-app"); scatta("0-9-app", web); chiudi()
        XCTAssertTrue(bene, "neanche example.com si apre dall'icona"); inFondo()
    }

    func test1MettiSullaHome() throws {
        let indirizzo = "https://\(sito)/#k=abcdefghijklmnopqrstuvwxyz"; apri(indirizzo); _ = safari.wait(for: .runningForeground, timeout: 30)
        var arrivata = aspetta(safari, "scene su", "1-safari", 120)
        if !arrivata { // su un Mac appena acceso la rete del finto iPhone a volte non parte, e Safari resta sulla sua pagina vuota
            safari.terminate(); sleep(3); apri(indirizzo); arrivata = aspetta(safari, "scene su", "1-safari-riprova", 240); print("PAROLE safari: la prima volta non caricava (\(arrivata ? "poi si è aperta" : "e neanche la seconda"))")
        }
        XCTAssertTrue(arrivata, "in Safari i progressi non arrivano"); scatta("1-safari")
        // il tasto in cima alla Home: si deve poter toccare senza scorrere
        sleep(2)
        guard let metti = trova(safari, ["Mettila tra le tue app"], [.link], attesa: 20) else { scatta("2-tasto", safari); throw Manca(cosa: "il tasto «Mettila tra le tue app»") }
        metti.tap(); var guida = aspetta(safari, "Quattro tocchi", "3-guida", 20)
        if !guida { metti.tap(); guida = aspetta(safari, "Quattro tocchi", "3-guida-riprova", 40); print("PAROLE guida: c'è voluto un secondo tocco (\(guida ? "poi si è aperta" : "e non si è aperta lo stesso"))") }
        XCTAssertTrue(guida, "la guida non si apre"); sleep(2); scatta("3-guida", safari)
        try mettiSullaHome("SecNas", "")
        let bene = apriIcona("SecNas", "scene su", "9-app"); sleep(2); scatta("9-app", web); sleep(5); scatta("9-app-dopo") // la seconda dice se lo schermo si ridisegna da solo
        XCTAssertTrue(bene, "aperta dall'icona non trova i progressi")
        XCTAssertFalse(web.buttons["ShareButton"].exists, "si è aperta dentro Safari, non come app")
        guard let salva = trova(web, ["Salva"], [.link, .button]) else { throw Manca(cosa: "Salva") }
        salva.tap() // l'app lo dice da sola quando ha messo via tutto per quando manca la rete
        if !web.staticTexts["Il codice di questo dispositivo"].firstMatch.waitForExistence(timeout: 20) { salva.tap(); print("PAROLE salva: c'è voluto un secondo tocco") } // su un Mac lento il primo a volte va perso
        XCTAssertTrue(aspetta(web, "Pronta anche senza rete", "9b-salva", 120), "non mette via tutto per quando manca la rete"); scatta("9b-salva", web); inFondo()
    }

    /// L'orologio in alto quando l'app diventa chiara (la pagina finta è barra.py): con un'icona messa quando era scura, e con una messa dopo. Dice tutto nelle foto.
    func test7Barra() throws {
        func veste(_ n: Int) { let s = DispatchSemaphore(value: 0); URLSession.shared.dataTask(with: URL(string: "http://localhost:8080/v/\(n)")!) { _, _, _ in s.signal() }.resume(); _ = s.wait(timeout: .now() + 20) }
        func guarda(_ icona: String, _ n: Int, _ nome: String) {
            chiudi(); molla.activate(); sleep(1); veste(n); _ = apriIcona(icona, "scene su \(n)", nome); sleep(2); scatta(nome, web)
            web.swipeUp(velocity: .slow); sleep(2); scatta(nome + "-giu", web)
        }
        XCUIDevice.shared.appearance = .dark
        for (n, dopo) in [(0, [1, 2]), (1, [1]), (2, [2])] {
            veste(n); apri("http://localhost:8080/?\(n)"); _ = safari.wait(for: .runningForeground, timeout: 30)
            if !aspetta(safari, "scene su \(n)", "b\(n)-safari", 150) { apri("http://localhost:8080/?\(n)&2"); XCTAssertTrue(aspetta(safari, "scene su \(n)", "b\(n)-safari-riprova", 240), "la pagina finta non si apre") }
            try mettiSullaHome("Barra\(n)", "b\(n)-")
            for d in dopo { guarda("Barra\(n)", d, "icona\(n)-vestito\(d)") }
        }
        inFondo()
    }

    /// Quando un elenco se ne va con dentro una carta storta, Safari pulisce solo il riquadro dell'elenco: l'angolo che ne usciva resta sullo schermo. Quattro modi, uno sotto l'altro (barra.py, /resti): la foto dice quali funzionano.
    func test8Resti() throws {
        apri("http://localhost:8080/resti"); _ = safari.wait(for: .runningForeground, timeout: 30)
        if !aspetta(safari, "pronte", "r-prima", 150) { apri("http://localhost:8080/resti?2"); XCTAssertTrue(aspetta(safari, "pronte", "r-prima-riprova", 240), "la pagina finta non si apre") }
        sleep(2); chiudiSuggerimenti(); scatta("r-prima", safari); var tolte = false
        for _ in 0..<4 where !tolte { chiudiSuggerimenti(); trova(safari, ["Togli le carte"], [.button], attesa: 20)?.tap(); tolte = aspetta(safari, "carte tolte", "r-dopo", 15) } // un suggerimento di Safari può coprire il tasto
        XCTAssertTrue(tolte, "le carte non se ne vanno"); sleep(2); scatta("r-dopo", safari); print("PAROLE resti nella foto: \(resti("r-dopo"))")
        inFondo()
    }

    /// L'app vera in Safari, su più indirizzi: si tocca la prima risposta, «Rispondi», e si guarda se della carta azzurra resta un angolo sopra il verdetto. SITI="indirizzo indirizzo".
    func test9Risposta() throws {
        let siti = (ProcessInfo.processInfo.environment["SITI"] ?? sito).split(separator: " ").map(String.init)
        for (i, s) in siti.enumerated() {
            apri("https://\(s)/#partita"); _ = safari.wait(for: .runningForeground, timeout: 30); sleep(6); chiudiSuggerimenti()
            for _ in 0..<12 where !safari.switches.firstMatch.exists { trova(safari, ["Entra nel capitolo", "Inizia a giocare"], [.button], attesa: 12)?.tap(); sleep(3) }
            guard safari.switches.firstMatch.waitForExistence(timeout: 20) else { scatta("s\(i)-niente", safari); print("PAROLE \(s): la prima scena non arriva"); continue }
            for _ in 0..<3 where safari.switches.firstMatch.frame.midY > safari.frame.height * 0.75 { safari.swipeUp(velocity: .slow); sleep(2) }
            for _ in 0..<4 where safari.switches.firstMatch.value as? String != "1" { chiudiSuggerimenti(); safari.switches.firstMatch.tap(); sleep(2) } // un suggerimento di Safari può coprire la risposta
            scatta("s\(i)-scelta", safari); trova(safari, ["Rispondi"])?.tap(); sleep(3); scatta("s\(i)-dopo", safari); let subito = resti("s\(i)-dopo")
            safari.swipeDown(velocity: .slow); sleep(2); scatta("s\(i)-su", safari); print("PAROLE \(s): resti subito \(subito), scorrendo in su \(resti("s\(i)-su"))")
        }
        inFondo()
    }

    /// Dall'icona: che cosa ferma davvero i due tocchi in fretta e le due dita (barra.py, /zoom?v=N). Ogni prova si ripete, perché su un Mac lento qualcuna scappa.
    func test10Zoom() throws {
        for n in 0..<5 {
            apri("http://localhost:8080/zoom?v=\(n)"); _ = safari.wait(for: .runningForeground, timeout: 30)
            if !aspetta(safari, "scala", "z\(n)-safari", 120) { apri("http://localhost:8080/zoom?v=\(n)&2"); XCTAssertTrue(aspetta(safari, "scala", "z\(n)-safari-riprova", 240), "la pagina finta non si apre") }
            try mettiSullaHome("Zoom\(n)", "z\(n)-")
            func apre() { chiudi(); molla.activate(); sleep(1); _ = apriIcona("Zoom\(n)", "scala", "z\(n)-icona"); sleep(2) }
            func scala() -> String { sleep(1); return web.descendants(matching: .staticText).matching(NSPredicate(format: "label BEGINSWITH 'scala'")).firstMatch.label }
            apre()
            for (nome, dove) in [("titolo", CGVector(dx: 0.2, dy: 0.165)), ("testo", CGVector(dx: 0.4, dy: 0.235)), ("titolo", CGVector(dx: 0.2, dy: 0.165)), ("testo", CGVector(dx: 0.4, dy: 0.235)), ("vuoto", CGVector(dx: 0.6, dy: 0.7))] {
                web.coordinate(withNormalizedOffset: dove).doubleTap(); sleep(1); let s = scala(); print("PAROLE zoom \(n), due tocchi, \(nome): \(s)"); if !s.hasPrefix("scala 1.00") { scatta("z\(n)-\(nome)", web); apre() }
            }
            web.pinch(withScale: 2.5, velocity: 2); sleep(1); print("PAROLE zoom \(n), due dita: \(scala())"); chiudi()
        }
        inFondo()
    }

    /// L'app vera con dentro un registratore di tocchi (copie dell'app, gli indirizzi stanno in SITI e l'icona si chiama come il ramo): che cosa arriva alla pagina quando si tocca due volte in fretta, e se si ingrandisce. g giù, s su, quanti ms dopo quello prima, n se non si poteva fermare, f se fermato, poi che cosa c'era sotto e quanto ha tardato.
    /// Fermare il secondo tocco non basta sempre: capita una volta ogni tanto, più spesso appena aperta l'app, quindi si riapre tante volte.
    func test11Tocchi() throws {
        for s in (ProcessInfo.processInfo.environment["SITI"] ?? sito).split(separator: " ").map(String.init) {
            let icona = s.prefix(while: { $0 != "." }).capitalized, indirizzo = "https://\(s)/#k=abcdefghijklmnopqrstuvwxyz"; var tante = 0, grandi = 0
            apri(indirizzo); _ = safari.wait(for: .runningForeground, timeout: 30)
            if !aspetta(safari, "scene su", "t-\(icona)-safari", 120) { safari.terminate(); sleep(3); apri(indirizzo); XCTAssertTrue(aspetta(safari, "scene su", "t-\(icona)-safari-riprova", 240), "la copia non si apre") }
            sleep(2); try mettiSullaHome(icona, "t-\(icona)-")
            func apre() { chiudi(); molla.activate(); sleep(1); _ = apriIcona(icona, "scene su", "t-\(icona)-icona"); sleep(2) }
            func diario() -> String { sleep(1); return web.descendants(matching: .staticText).matching(NSPredicate(format: "label BEGINSWITH 'diag'")).firstMatch.label }
            for giro in 1...7 {
                apre(); if giro == 1 { scatta("t-\(icona)-prima", web) }
                for (nome, x, y) in [("data", 0.5, 0.55), ("titolo", 0.17, 0.515), ("data", 0.3, 0.55), ("titolo", 0.17, 0.515)] {
                    web.coordinate(withNormalizedOffset: .init(dx: x, dy: y)).doubleTap(); sleep(1); let d = diario(); tante += 1; if d.hasPrefix("diag 1.00") { continue }
                    grandi += 1; print("PAROLE tocchi \(icona) \(giro), \(nome): \(d)"); scatta("t-\(icona)-\(giro)-\(nome)", web); apre()
                }
                web.pinch(withScale: 2.5, velocity: 2); let d = diario(); if !d.hasPrefix("diag 1.00") { print("PAROLE tocchi \(icona) \(giro), due dita: \(d)") }
            }
            print("PAROLE tocchi \(icona): ingrandita \(grandi) volte su \(tante)"); chiudi()
        }
        inFondo()
    }

    func test2SenzaRete() throws {
        chiudi(); molla.activate()
        let bene = apriIcona("SecNas", "scene su", "10-senza-rete"); scatta("10-senza-rete", web); XCTAssertTrue(bene, "senza rete non si apre con i progressi")
        guard let gioca = trova(web, ["Gioca"]) else { throw Manca(cosa: "Gioca") }
        gioca.tap()
        let rispondi = web.buttons.matching(NSPredicate(format: "label == 'Rispondi' OR label == 'Entra nel capitolo'")).firstMatch
        XCTAssertTrue(rispondi.waitForExistence(timeout: 20), "senza rete non si gioca"); sleep(1); scatta("11-gioco"); inFondo()
    }

    // Dall'icona si deve comportare come un'app, non come una pagina.

    /// Foto fatte mentre il dito tiene ancora: il gesto occupa il filo principale, queste vanno su un altro. Alzato il dito non ne comincia altre: su un Mac lento verrebbero dopo, con l'app già chiusa.
    let finite = DispatchSemaphore(value: 0)
    var tiene = false, fatte = 0
    @objc func scattaMentreTiene(_ nome: String) { for i in 1...6 { usleep(500_000); if !tiene { break }; scatta("\(nome)-\(i)"); fatte = i }; finite.signal() }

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

    /// La foto a un punto per pixel, a colori: rosso, verde, blu, e uno che non serve.
    func colori(_ nome: String, _ fai: (Int, Int, Int, Int, Int) -> Void) {
        guard let i = UIImage(contentsOfFile: "\(foto)/\(nome).png")?.cgImage else { return }
        let l = i.width / 3, h = i.height / 3; var v = [UInt8](repeating: 0, count: l * h * 4)
        v.withUnsafeMutableBytes { m in
            let c = CGContext(data: m.baseAddress, width: l, height: h, bitsPerComponent: 8, bytesPerRow: l * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
            c?.draw(i, in: CGRect(x: 0, y: 0, width: l, height: h))
        }
        for y in 0..<h { for x in 0..<l { let k = (y * l + x) * 4; fai(x * 100 / l, y * 100 / h, Int(v[k]), Int(v[k + 1]), Int(v[k + 2])) } }
    }

    /// Quante fettine azzurre ci sono: strisce alte pochi punti, che nell'app non esistono (la carta scelta è alta almeno 50).
    func resti(_ nome: String) -> [String] {
        guard let i = UIImage(contentsOfFile: "\(foto)/\(nome).png")?.cgImage else { return ["manca la foto"] }
        let l = i.width / 3, h = i.height / 3; var v = [UInt8](repeating: 0, count: l * h * 4)
        v.withUnsafeMutableBytes { m in
            let c = CGContext(data: m.baseAddress, width: l, height: h, bitsPerComponent: 8, bytesPerRow: l * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
            c?.draw(i, in: CGRect(x: 0, y: 0, width: l, height: h))
        }
        let righe = (0..<h).map { y in (0..<l).filter { x in let k = (y * l + x) * 4; return abs(Int(v[k]) - 122) < 34 && abs(Int(v[k + 1]) - 224) < 22 && abs(Int(v[k + 2]) - 224) < 22 }.count }
        var out: [String] = [], y = 0
        while y < h {
            guard righe[y] > 9 else { y += 1; continue }
            let da = y; while y < h && righe[y] > 9 { y += 1 }
            if y - da < 9, (righe[da..<y].max() ?? 0) > 30 { out.append("a \(da), alta \(y - da), larga \(righe[da..<y].max() ?? 0)") }
        }
        return out // le fettine vere sono larghe da 70 punti in su; il ciano stretto è la faccia dell'omino nero
    }

    /// C'è una scritta scelta? Le due palline blu dell'iPhone si vedono solo nella foto, il suo menu non sta tra gli elementi dell'app.
    func scelta(_ nome: String) -> Bool { var n = 0; colori(nome) { _, _, r, g, b in if b > 200 && r < 70 && g > 80 && g < 170 { n += 1 } }; return n > 20 }

    /// La tastiera è aperta? In fondo allo schermo i suoi tasti stanno su un grigio. L'app lì di grigi non ne ha: solo bianco, menta, nero pieno e i suoi colori.
    func tastiera(_ nome: String) -> Bool {
        var n = 0, grigi = 0
        colori(nome) { x, y, r, g, b in
            guard x > 35 && x < 65 && y > 80 && y < 92 else { return }
            let alto = max(r, g, b), basso = min(r, g, b); n += 1
            if alto - basso < 18 && basso > 24 && alto < 250 && !(g > r + 5 && g > b + 5) { grigi += 1 }
        }
        return n > 0 && grigi * 100 / n > 12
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
        let inizio = Date(); scatta(nome); let una = Date().timeIntervalSince(inizio) // quanto ci mette una foto su questo Mac: il dito tiene abbastanza da farne un paio
        let qui = web.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: da)), la = web.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: a))
        tiene = true; fatte = 0; performSelector(inBackground: #selector(scattaMentreTiene(_:)), with: nome)
        qui.press(forDuration: 0.05, thenDragTo: la, withVelocity: .default, thenHoldForDuration: max(3, min(20, una * 3)))
        tiene = false; let chiuse = finite.wait(timeout: .now() + 120) == .success; sleep(1)
        guard chiuse, fatte > 0 else { print("PAROLE foto \(nome): nessuna mentre il dito teneva"); return false }
        return !(1...fatte).contains { !uguali(nome, "\(nome)-\($0)") }
    }

    /// Dopo aver tenuto premuto: è uscito un menu con una di queste voci?
    func esce(_ voci: [String]) -> Bool {
        web.descendants(matching: .any).matching(NSPredicate(format: "label IN %@", voci)).firstMatch.waitForExistence(timeout: 3)
    }

    func test3ComeUnApp() throws {
        var male: [String] = []
        func esito(_ cosa: String, _ bene: Bool) { print("PAROLE dito, \(cosa): \(bene ? "bene" : "MALE")"); if !bene { male.append(cosa) } }
        func daCapo() -> Bool { chiudi(); molla.activate(); sleep(1); let ok = apriIcona("SecNas", "scene su", "12-app"); sleep(3); return ok }

        XCTAssertTrue(daCapo(), "non si apre dall'icona")
        for nome in ["Forza", "Gioca"] {
            guard let tasto = trova(web, [nome], [.link]) ?? trova(web, [nome]) else { throw Manca(cosa: nome) }
            tasto.press(forDuration: 1.6); let menu = esce(["Copia link", "Copy Link", "Apri", "Open"]); scatta("12-premuto-\(nome)", web)
            esito("tenere premuto \(nome) non fa uscire il menu dei link", !menu)
            if menu { _ = daCapo() }
        }
        let scritta = web.staticTexts.matching(NSPredicate(format: "label CONTAINS 'scene su'")).firstMatch
        scritta.press(forDuration: 1.6); sleep(2); scatta("12-premuta-scritta", web)
        esito("tenere premuta una scritta non la seleziona", !scelta("12-premuta-scritta")); _ = daCapo()

        esito("tirata giù dalla cima la pagina resta ferma", resta(da: 0.25, a: 0.7, "13-cima"))
        esito("trascinare la barra in basso non fa scorrere la pagina", resta(da: 0.92, a: 0.45, "13-barra")); _ = daCapo()
        web.swipeUp(); sleep(2); scatta("14-a-meta")
        for _ in 0..<9 { web.swipeUp(velocity: .fast) }
        sleep(2); esito("tirata su dal fondo la pagina resta ferma", resta(da: 0.65, a: 0.25, "14-fondo")); _ = daCapo()

        // dove non c'è un tasto e dentro le righe che scorrono da sole Safari ha regole sue: si prova in più punti
        scatta("15-prima"); web.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.55)).doubleTap(); sleep(2); scatta("15-due-tocchi")
        let ferma = uguali("15-prima", "15-due-tocchi"); esito("due tocchi non ingrandiscono", ferma); if !ferma { _ = daCapo(); scatta("15-prima") }
        web.coordinate(withNormalizedOffset: .init(dx: 0.17, dy: 0.515)).doubleTap(); sleep(2); scatta("15-due-tocchi-titolo")
        let ancora = uguali("15-prima", "15-due-tocchi-titolo"); esito("due tocchi su un titolo non ingrandiscono", ancora); if !ancora { _ = daCapo(); scatta("15-prima") }
        web.pinch(withScale: 2.5, velocity: 2); sleep(2); scatta("15-due-dita")
        esito("due dita non ingrandiscono", uguali("15-prima", "15-due-dita"))
        let carta = web.links.matching(NSPredicate(format: "label CONTAINS 'Ripasso'")).firstMatch
        if carta.exists { carta.pinch(withScale: 2.5, velocity: 2); sleep(2); scatta("15-due-dita-carta"); esito("due dita sulle carte non ingrandiscono", uguali("15-prima", "15-due-dita-carta") || abs(dove("Esci", .button).width - 46) < 2) } /* due dita così vicine a volte valgono un tocco e aprono la carta: conta che sia grande come sempre */ else { print("PAROLE dito, la carta «Ripasso» non si trova") }
        _ = daCapo()

        for nome in ["Forza", "Sigle"] { (trova(web, [nome], [.link]) ?? trova(web, [nome]))?.tap(); sleep(2) }
        scatta("16-sigle")
        web.coordinate(withNormalizedOffset: .init(dx: 0.002, dy: 0.5)).press(forDuration: 0.05, thenDragTo: web.coordinate(withNormalizedOffset: .init(dx: 0.9, dy: 0.5)))
        sleep(3); scatta("16-dal-bordo"); esito("strisciare dal bordo non torna alla schermata di prima", uguali("16-sigle", "16-dal-bordo")); _ = daCapo()

        // il testo inglese invece si deve poter tenere premuto: da lì l'iPhone lo traduce
        trova(web, ["Gioca"])?.tap(); sleep(2); trova(web, ["Entra nel capitolo"], attesa: 3)?.tap(); sleep(2)
        let scena = web.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "(?s).{50,}")).firstMatch
        // se il finto iPhone resta fermo ad aspettare la rete, dopo 20 secondi l'app offre «Riprova»: toccandolo si deve riprendere
        if !scena.waitForExistence(timeout: 25), let riprova = trova(web, ["Riprova"], [.button], attesa: 5) { print("PAROLE dito, la scena non arrivava: riprovo"); sleep(100); riprova.tap() }
        if scena.waitForExistence(timeout: 25) {
            sleep(1); scatta("17-prima"); scena.doubleTap(); sleep(2); scatta("17-due-tocchi"); esito("due tocchi sul testo della scena non ingrandiscono", uguali("17-prima", "17-due-tocchi"))
            if let italiano = trova(web, ["Leggi in italiano"], [.button], attesa: 3) { // su un tasto i due tocchi contano (si apre e si richiude), ma la pagina resta grande uguale
                let esci = dove("Esci", .button); italiano.doubleTap(); sleep(2); scatta("17-due-tocchi-tasto"); esito("due tocchi su un tasto non ingrandiscono", !esci.isNull && fermo(esci, dove("Esci", .button)))
                var tutti = trova(web, ["Leggi in italiano"], [.button], attesa: 3) != nil
                for _ in 0..<3 where !tutti { trova(web, ["Nascondi l'italiano"], [.button], attesa: 3)?.tap(); sleep(2); trova(web, ["Leggi in italiano"], [.button], attesa: 3)?.doubleTap(); sleep(2); tutti = trova(web, ["Leggi in italiano"], [.button], attesa: 3) != nil } // su un Mac lento il secondo tocco può arrivare mentre la pagina si rifà
                esito("e su un tasto contano tutti e due", tutti)
            }
            scena.press(forDuration: 1.6); sleep(2)
        }
        scatta("17-scena", web); esito("il testo della scena si può scegliere, copiare e tradurre", scelta("17-scena"))

        // sapere la risposta non basta: prima di «Avanti» l'app chiede il perché
        web.coordinate(withNormalizedOffset: .init(dx: 0.4, dy: 0.118)).tap(); sleep(1) // un tocco dove non c'è niente chiude il menu del testo scelto
        let tocchi = finoAdAvanti("17-perche"); scatta("17-spiegazione", web); esito("la risposta scelta se ne va senza lasciare resti\(rimasti.isEmpty ? "" : " (\(rimasti.joined(separator: "; ")))")", rimasti.isEmpty); print("PAROLE dito, prima di «Avanti» ci sono voluti \(tocchi) tocchi")
        esito("dopo la risposta chiede il perché, e solo dopo c'è «Avanti»", tocchi >= 2)
        web.coordinate(withNormalizedOffset: .init(dx: 0.4, dy: 0.72)).doubleTap(); sleep(2); scatta("17-due-tocchi-spenta") // una risposta già data è un tasto spento
        esito("due tocchi su una risposta già data non ingrandiscono", uguali("17-spiegazione", "17-due-tocchi-spenta"))
        inFondo(); XCTAssertTrue(male.isEmpty, "sembra ancora un sito: " + male.joined(separator: "; "))
    }

    // Si scrive con la tastiera. I due salvataggi di prova hanno scene già scadute, 60 da scrivere a memoria e 48 da cercare in una lista: ogni corsa ne consuma una.

    var male: [String] = []
    func esito(_ cosa: String, _ bene: Bool) { print("PAROLE tastiera, \(cosa): \(bene ? "bene" : "MALE")"); if !bene { male.append(cosa) } }
    func dove(_ nome: String, _ tipo: XCUIElement.ElementType) -> CGRect {
        let e = web.descendants(matching: tipo).matching(NSPredicate(format: "label ==[c] %@", nome)).firstMatch
        return e.exists ? e.frame : .null
    }
    func tocca(_ r: CGRect) {
        guard !r.isNull else { XCTFail("quello che c'era da toccare non c'è"); return }
        web.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: r.midX, dy: r.midY)).tap()
    }
    func fermo(_ a: CGRect, _ b: CGRect) -> Bool { !a.isNull && !b.isNull && abs(a.minY - b.minY) < 3 && abs(a.minX - b.minX) < 3 }

    /// La prima volta la tastiera del finto iPhone può metterci parecchio a uscire: si aspetta di vederla.
    func esceTastiera(_ foto: String) -> Bool {
        for _ in 0..<8 { sleep(2); scatta(foto, web); if tastiera(foto) { return true } }
        return false
    }

    /// Apre l'app dall'icona e arriva alla casella dove si scrive il codice di un altro dispositivo.
    func apriSalva(_ nome: String) -> XCUIElement {
        chiudi(); molla.activate(); sleep(1); XCTAssertTrue(apriIcona("SecNas", "scene su", nome), "non si apre dall'icona"); sleep(2)
        let casella = web.textFields.firstMatch
        tocca(dove("Salva", .link)); XCTAssertTrue(casella.waitForExistence(timeout: 20), "manca la casella del codice"); sleep(2)
        return casella
    }

    var rimasti: [String] = []

    /// Una scena con le risposte già pronte: si tocca una risposta, poi un motivo dopo l'altro, finché esce «Avanti». Dice quante volte si è dovuto rispondere (-1: «Avanti» non esce).
    func finoAdAvanti(_ nome: String) -> Int {
        let voce = web.switches.matching(NSPredicate(format: "isEnabled == true")).firstMatch
        for n in 0..<12 {
            if !dove("Avanti", .button).isNull { return n }
            guard voce.waitForExistence(timeout: 10) else { return -1 }
            for _ in 0..<3 where voce.frame.midY > web.frame.height * 0.82 { web.swipeUp(velocity: .slow); sleep(2) }
            for _ in 0..<3 where voce.frame.midY < web.frame.height * 0.14 { web.swipeDown(velocity: .slow); sleep(2) }
            tocca(voce.frame); sleep(1); scatta("\(nome)-\(n)", web); tocca(dove("Rispondi", .button)); sleep(2)
            if n == 0 { web.swipeDown(velocity: .slow); sleep(2); scatta("\(nome)-resti"); rimasti = resti("\(nome)-resti") } // la risposta scelta era la prima: sopra il verdetto non ne deve restare nemmeno un angolo
        }
        return -1
    }

    /// Una scena sbagliata dalla corsa di prima torna per prima, con le risposte già pronte: si risponde e si va avanti finché ne arriva una con la casella.
    func finoAllaCasella() {
        for _ in 0..<8 where !web.textFields.firstMatch.exists && !web.searchFields.firstMatch.exists {
            guard web.switches.firstMatch.waitForExistence(timeout: 10) else { return }
            _ = finoAdAvanti("19-perche"); tocca(dove("Avanti", .button)); sleep(3)
        }
    }

    /// La casella resta in vista, la barra in cima non si muove, quella in basso non galleggia a metà schermo, e dopo torna tutto a posto.
    func test4Tastiera() throws {
        let casella = apriSalva("18-app"), alto = web.frame.height, barra = dove("Gioca", .link)
        scatta("18-salva"); tocca(casella.frame)
        esito("si apre toccando il codice", esceTastiera("18-tastiera")); print("PAROLE tastiera, casella del codice \(casella.frame), schermo \(alto)")
        esito("nel codice la casella resta in vista", casella.frame.minY > 60 && casella.frame.maxY < alto * 0.58)
        esito("nel codice la barra in basso non galleggia", dove("Gioca", .link).isNull)
        casella.typeText("tastieradellaprovadelfint\(finale)\n"); sleep(8); scatta("18-collegato", web)
        esito("dopo il codice la barra in basso torna al suo posto", !tastiera("18-collegato") && fermo(barra, dove("Gioca", .link)))

        tocca(dove("Gioca", .link)); sleep(2); tocca(dove("Gioca", .button)); sleep(6); finoAllaCasella()
        XCTAssertTrue(casella.waitForExistence(timeout: 20), "la risposta da scrivere non arriva"); sleep(2); scatta("19-domanda", web)
        let esci = dove("Esci", .button); tocca(casella.frame); _ = esceTastiera("19-tastiera"); print("PAROLE tastiera, casella del gioco \(casella.frame), Esci \(esci) poi \(dove("Esci", .button))")
        esito("nel gioco la casella resta in vista", tastiera("19-tastiera") && casella.frame.minY > esci.maxY && casella.frame.maxY < alto * 0.58)
        let domanda = web.staticTexts.matching(NSPredicate(format: "label MATCHES %@ AND NOT label BEGINSWITH 'Non serve'", "(?s).{36,}")).firstMatch.frame; /* non il suggerimento sotto la casella */ print("PAROLE tastiera, domanda \(domanda)")
        esito("nel gioco la domanda si legge mentre si scrive", domanda.minY > esci.maxY - 4 && domanda.maxY < casella.frame.minY)
        esito("nel gioco la barra in cima resta ferma", fermo(esci, dove("Esci", .button)))
        esito("nel gioco la barra in basso non galleggia", dove("Rispondi", .button).isNull)
        casella.typeText("risk"); sleep(1); scatta("19-scritto"); casella.typeText("\n"); sleep(3); scatta("19-risposta", web)
        esito("la risposta scritta arriva", !casella.exists && !dove("Avanti", .button).isNull); esito("dopo la risposta se ne va da sola", !tastiera("19-risposta"))
        esito("dopo la risposta la barra in cima torna al suo posto", fermo(esci, dove("Esci", .button)))
        inFondo(); XCTAssertTrue(male.isEmpty, "con la tastiera qualcosa non va: " + male.joined(separator: "; "))
    }

    /// La lista lunga con la ricerca: si tocca una risposta mentre la tastiera è ancora aperta, e il tocco non deve andare perso.
    func test5Cerca() throws {
        let codice = apriSalva("20-app"), alto = web.frame.height
        tocca(codice.frame); sleep(3); codice.typeText("listadellaprovadelfint\(finale)xyz\n"); sleep(8); scatta("20-collegato", web)
        tocca(dove("Gioca", .link)); sleep(2); tocca(dove("Gioca", .button)); sleep(6); finoAllaCasella(); scatta("20-domanda", web)
        let casella = web.searchFields.firstMatch.exists ? web.searchFields.firstMatch : web.textFields.firstMatch
        XCTAssertTrue(casella.exists, "la lista con la ricerca non arriva")
        let esci = dove("Esci", .button); tocca(casella.frame); _ = esceTastiera("20-tastiera"); print("PAROLE tastiera, casella della lista \(casella.frame), Esci \(esci) poi \(dove("Esci", .button))")
        esito("nella lista la casella resta in vista", tastiera("20-tastiera") && casella.frame.minY > esci.maxY && casella.frame.maxY < alto * 0.58)
        esito("nella lista la barra in cima resta ferma", fermo(esci, dove("Esci", .button)))
        esito("nella lista la barra in basso non galleggia", dove("Rispondi", .button).isNull)
        casella.typeText("a"); sleep(1); scatta("20-cercato", web)
        let sotto = casella.frame.maxY, risposte = web.switches.allElementsBoundByIndex.map { ($0.label, $0.frame) }.filter { $0.1.minY >= sotto && $0.1.maxY < alto * 0.58 }
        print("PAROLE tastiera, risposte in vista sopra i tasti: \(risposte.map { $0.0 })"); esito("cercando si vede almeno una risposta", !risposte.isEmpty)
        if let prima = risposte.first {
            tocca(prima.1); sleep(3); scatta("20-scelta", web); let rispondi = web.buttons["Rispondi"].firstMatch
            esito("toccata con la tastiera aperta resta scelta", rispondi.exists && rispondi.isEnabled); esito("scelta la risposta la tastiera se ne va", !tastiera("20-scelta"))
            if rispondi.exists { tocca(rispondi.frame); sleep(3); scatta("20-risposta", web); esito("e si può rispondere", !dove("Avanti", .button).isNull) }
        }
        inFondo(); XCTAssertTrue(male.isEmpty, "nella lista qualcosa non va: " + male.joined(separator: "; "))
    }

    /// «Scarica i progressi» apre il foglio «Condividi»: il file si salva davvero, e chiuso il foglio l'app è ancora lì (un file scaricato la coprirebbe senza un tasto per tornare).
    func test6Scarica() throws {
        _ = apriSalva("21-app"); let tasto = web.buttons["Scarica i progressi"].firstMatch, barra = dove("Gioca", .link)
        for _ in 0..<5 where !toccabile(tasto) { web.swipeUp(); sleep(1) }
        tasto.tap(); sleep(4); scatta("21-foglio", web)
        let salva = trova(web, ["Salva su File", "Salva in File", "Save to Files"], [.cell, .button], attesa: 10); esito("si apre il foglio per salvare il file", salva != nil)
        if let salva {
            salva.tap(); sleep(5); scatta("21-dove", web)
            if let ok = trova(web, ["Salva", "Save"], [.button], attesa: 15) { ok.tap(); _ = web.staticTexts["Fatto."].firstMatch.waitForExistence(timeout: 60); sleep(2) } else { print("PAROLE file: manca il tasto per confermare") } // su un Mac lento il foglio di iOS ci mette parecchio a salvare e a chiudersi
        } else { trova(web, ["Chiudi", "Close", "Fine", "Done"], [.button], attesa: 3)?.tap(); sleep(2) }
        scatta("21-dopo", web); esito("salvato il file l'app è ancora lì", fermo(barra, dove("Gioca", .link)))
        esito("e lo dice", web.staticTexts["Fatto."].firstMatch.exists)
        inFondo(); XCTAssertTrue(male.isEmpty, "con il file qualcosa non va: " + male.joined(separator: "; "))
    }
}
