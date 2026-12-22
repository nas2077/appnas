import SwiftUI
import WebKit

/// Un guscio per qualunque app web: si apre a schermo intero, tiene i dati, funziona senza rete se la pagina lo prevede.
/// Indirizzo e colori arrivano da app/<nome>/app.json, scritti nell'Info.plist da strumenti/prepara.py.
@main
struct Guscio: App {
    @StateObject private var stato = Stato()
    var body: some Scene {
        WindowGroup {
            Pagina(stato: stato)
                .ignoresSafeArea()
                .background(Color("Sfondo").ignoresSafeArea())
                .overlay { if stato.senzaRete { Avviso(riprova: stato.riprova) } }
                .onOpenURL { stato.apri(link: $0) }
        }
    }
}

struct Avviso: View {
    let riprova: () -> Void
    var body: some View {
        VStack(spacing: 16) {
            Text("Serve la rete").font(.title2.bold())
            Text("Solo la prima volta, per scaricare l'app. Poi funziona anche senza.").multilineTextAlignment(.center)
            Button("Riprova", action: riprova).buttonStyle(.borderedProminent)
        }
        .padding(32).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color("Sfondo"))
    }
}

@MainActor
final class Stato: NSObject, ObservableObject {
    @Published var senzaRete = false
    let casa: URL
    let web: WKWebView
    private var scaricato: [ObjectIdentifier: URL] = [:]

    override init() {
        casa = URL(string: Bundle.main.object(forInfoDictionaryKey: "Indirizzo") as? String ?? "")!
        let c = WKWebViewConfiguration()
        c.limitsNavigationsToAppBoundDomains = true // con WKAppBoundDomains accende i service worker: l'app vive senza rete
        c.applicationNameForUserAgent = "appnas"
        c.allowsInlineMediaPlayback = true
        web = WKWebView(frame: .zero, configuration: c)
        super.init()
        web.navigationDelegate = self
        web.uiDelegate = self
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.isOpaque = false
        web.backgroundColor = UIColor(named: "Sfondo")
        web.scrollView.backgroundColor = UIColor(named: "Sfondo")
        #if DEBUG
        if #available(iOS 16.4, *) { web.isInspectable = true }
        #endif
        riprova()
    }

    func riprova() { senzaRete = false; web.load(URLRequest(url: casa)) }

    /// secnas://apri?k=CODICE apre la pagina con #k=CODICE (così il salvataggio passa da Safari all'app)
    func apri(link: URL) {
        guard var p = URLComponents(url: casa, resolvingAgainstBaseURL: false) else { return }
        p.percentEncodedFragment = URLComponents(url: link, resolvingAgainstBaseURL: false)?.percentEncodedQuery
        if let u = p.url { web.load(URLRequest(url: u)) }
    }

    private func finestra() -> UIViewController? {
        var v = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first?.rootViewController
        while let sopra = v?.presentedViewController { v = sopra }
        return v
    }
}

extension Stato: WKNavigationDelegate {
    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler fine: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
        if a.shouldPerformDownload { return fine(.download) }
        guard let u = a.request.url, let s = u.scheme?.lowercased() else { return fine(.cancel) }
        if ["blob", "data", "about"].contains(s) || u.host == casa.host { return fine(.allow) }
        if a.targetFrame?.isMainFrame ?? true { UIApplication.shared.open(u); return fine(.cancel) } // gli altri siti si aprono in Safari
        fine(.allow)
    }
    func webView(_ w: WKWebView, navigationAction: WKNavigationAction, didBecome d: WKDownload) { d.delegate = self }
    func webView(_ w: WKWebView, navigationResponse: WKNavigationResponse, didBecome d: WKDownload) { d.delegate = self }
    func webView(_ w: WKWebView, didFailProvisionalNavigation n: WKNavigation!, withError e: Error) {
        let c = (e as NSError).code
        if c != NSURLErrorCancelled && c != 102 { senzaRete = true } // 102: pagina diventata un file da scaricare
    }
    func webViewWebContentProcessDidTerminate(_ w: WKWebView) { w.reload() }
    #if DEBUG
    func webView(_ w: WKWebView, didFinish n: WKNavigation!) {
        if !Prova.fatta, let l = ProcessInfo.processInfo.environment["PROVA_LINK"], let u = URL(string: l) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { self.apri(link: u) }
        }
        Prova.parti(w)
    }
    #endif
}

extension Stato: WKUIDelegate {
    func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let u = a.request.url { if u.host == casa.host { w.load(a.request) } else { UIApplication.shared.open(u) } }
        return nil
    }
    func webView(_ w: WKWebView, runJavaScriptAlertPanelWithMessage m: String, initiatedByFrame f: WKFrameInfo, completionHandler fine: @escaping @MainActor () -> Void) {
        chiedi(m, annulla: false) { _ in fine() }
    }
    func webView(_ w: WKWebView, runJavaScriptConfirmPanelWithMessage m: String, initiatedByFrame f: WKFrameInfo, completionHandler fine: @escaping @MainActor (Bool) -> Void) {
        chiedi(m, annulla: true, fine: fine)
    }
    private func chiedi(_ m: String, annulla: Bool, fine: @escaping @MainActor (Bool) -> Void) {
        guard let v = finestra() else { return fine(false) }
        let a = UIAlertController(title: nil, message: m, preferredStyle: .alert)
        if annulla { a.addAction(UIAlertAction(title: "Annulla", style: .cancel) { _ in fine(false) }) }
        a.addAction(UIAlertAction(title: "OK", style: .default) { _ in fine(true) })
        v.present(a, animated: true)
    }
}

/// I file che la pagina fa scaricare (per esempio la copia dei progressi) passano dal foglio «Condividi».
extension Stato: WKDownloadDelegate {
    func download(_ d: WKDownload, decideDestinationUsing r: URLResponse, suggestedFilename nome: String, completionHandler fine: @escaping @MainActor (URL?) -> Void) {
        let cartella = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try? FileManager.default.createDirectory(at: cartella, withIntermediateDirectories: true)
        let u = cartella.appendingPathComponent(nome)
        scaricato[ObjectIdentifier(d)] = u
        fine(u)
    }
    func downloadDidFinish(_ d: WKDownload) {
        guard let u = scaricato.removeValue(forKey: ObjectIdentifier(d)), let v = finestra() else { return }
        let foglio = UIActivityViewController(activityItems: [u], applicationActivities: nil)
        foglio.popoverPresentationController?.sourceView = v.view
        v.present(foglio, animated: true)
    }
    func download(_ d: WKDownload, didFailWithError e: Error, resumeData: Data?) { scaricato.removeValue(forKey: ObjectIdentifier(d)) }
}

struct Pagina: UIViewRepresentable {
    let stato: Stato
    func makeUIView(context: Context) -> WKWebView { stato.web }
    func updateUIView(_ v: WKWebView, context: Context) {}
}

#if DEBUG
/// Solo nelle prove su GitHub: esegue app/<nome>/prova.js nella pagina e scrive il risultato nel registro.
@MainActor
enum Prova {
    static var fatta = false
    static func parti(_ w: WKWebView) {
        let e = ProcessInfo.processInfo.environment
        guard !fatta, let js = e["PROVA_JS"], let fase = e["PROVA_FASE"] else { return }
        fatta = true
        Task { @MainActor in
            do {
                let r = try await w.callAsyncJavaScript(js, arguments: ["fase": fase], contentWorld: .page)
                let d = try JSONSerialization.data(withJSONObject: r ?? NSNull(), options: [.fragmentsAllowed, .sortedKeys])
                print("ESITO " + (String(data: d, encoding: .utf8) ?? "?"))
            } catch { print("ESITO {\"ok\":false,\"errore\":\"\(String(describing: error).replacingOccurrences(of: "\"", with: "'").prefix(300))\"}") }
            fflush(stdout)
        }
    }
}
#endif
