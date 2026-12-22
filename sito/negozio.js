// L'elenco arriva dal deposito su GitHub: un'app nuova compare qui da sola. «#installa» apre dentro l'app la guida per metterla sulla schermata Home.
const lista = document.getElementById('app'), iphone = /iPhone|iPad|iPod/.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
if (!iphone) document.getElementById('intro').textContent = "Apri questa pagina dal telefono per averle tra le tue app. Da qui puoi usarle nel browser.";
const el = (t, p = {}, ...f) => { const e = Object.assign(document.createElement(t), p); e.append(...f); return e; };
fetch('https://raw.githubusercontent.com/nas2077/appnas/main/negozio/apps.json').then(r => { if (!r.ok) throw new Error(r.status); return r.json(); }).then(n => {
  lista.replaceChildren(...n.apps.map(a => {
    const apri = el('a', { className: 'btn chiaro', href: a.webURL, textContent: 'Nel browser' });
    const installa = el('a', { className: 'btn', href: a.webURL + '#installa', textContent: 'Installa' });
    return el('li', {}, el('img', { src: a.iconURL, alt: '', width: 84, height: 84 }), el('h2', { textContent: a.name }), el('p', { textContent: a.subtitle }), el('div', { className: 'azioni' }, ...(iphone ? [installa, apri] : [apri])));
  }));
}).catch(() => { lista.replaceChildren(el('li', { className: 'attesa', textContent: "L'elenco non arriva. Controlla la rete e ricarica la pagina." })); });
