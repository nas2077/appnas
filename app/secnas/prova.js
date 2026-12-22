// Prova automatica sul finto iPhone di GitHub. Riceve fase = "rete" (primo avvio), "link" (qualcuno apre secnas://apri?k=CODICE) o "senza" (sito irraggiungibile).
const aspetta = async (f, s = 40) => { for (let i = 0; i < s * 4; i++) { const x = await f(); if (x) return x; await new Promise(r => setTimeout(r, 250)); } throw new Error('tempo scaduto: ' + f); };
const $ = s => document.querySelector(s), testo = s => ($(s)?.textContent || '').trim();
await aspetta(() => $('[data-act=play]'));
if (fase === 'rete') {
  await aspetta(async () => (await caches.keys()).includes('secplus-scene') && await (await caches.open('secplus-scene')).match('content/map.json'), 60);
  const file = (await (await caches.open('secplus-scene')).keys()).length;
  return { ok: file > 25, titolo: testo('h1'), fileSalvati: file, codice: !!JSON.parse(localStorage.getItem('secplus801-sync')).code };
}
if (fase === 'link') { // i progressi passano da Safari all'app
  const k = 'abcdefghijklmnopqrstuvwxyz'; await aspetta(() => JSON.parse(localStorage.getItem('secplus801-sync')).code === k, 60);
  await aspetta(() => $('[data-act=play]') && location.hash === '#gioca'); return { ok: true, codicePassato: true };
}
$('[data-act=play]').click();
const entra = await aspetta(() => $('[data-act=enter]') || $('.opts .opt')); if (entra.matches('[data-act=enter]')) entra.click();
(await aspetta(() => $('.opts .opt'))).click(); $('[data-act=answer]').click(); await aspetta(() => $('.fb'));
return { ok: !!testo('.fb .why'), scena: testo('.ticket .scene').slice(0, 60), spiegazione: testo('.fb .why').slice(0, 60), salvate: Object.keys(JSON.parse(localStorage.getItem('secplus801-v2')).it).length };
