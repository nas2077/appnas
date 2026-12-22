"""Scrive negozio/apps.json, il file che SideStore e AltStore leggono come un negozio.
python3 strumenti/negozio.py <numero di build> <data ISO>   (le IPA stanno in ipa/<id>.ipa)"""
import hashlib, json, sys
from pathlib import Path

base = Path(__file__).resolve().parent.parent
build, data = sys.argv[1], sys.argv[2]
REPO, RAW = 'https://github.com/nas2077/appnas', 'https://raw.githubusercontent.com/nas2077/appnas/main'
apps = []
for cartella in sorted((base / 'app').iterdir()):
    a = json.loads((cartella / 'app.json').read_text(encoding='utf-8'))
    ipa = (base / 'ipa' / f'{a["id"]}.ipa').read_bytes()
    apps.append({
        'name': a['nome'], 'bundleIdentifier': f'it.nas.{a["id"]}', 'developerName': 'nas',
        'subtitle': a['sottotitolo'], 'localizedDescription': a['descrizione'],
        'iconURL': f'{RAW}/app/{a["id"]}/icona.png', 'tintColor': a['sfondo'].lstrip('#'),
        'webURL': a['indirizzo'],
        'versions': [{'version': f'1.0.{build}', 'buildVersion': build, 'date': data, 'localizedDescription': 'I contenuti si aggiornano da soli dentro l\'app.',
                      'downloadURL': f'{REPO}/releases/download/{a["id"]}/{a["id"]}.ipa', 'size': len(ipa), 'sha256': hashlib.sha256(ipa).hexdigest(), 'minOSVersion': '16.0'}],
        'appPermissions': {'entitlements': [], 'privacy': {}},
    })
negozio = {'name': 'appnas', 'subtitle': 'Le app di nas', 'description': 'App personali, gratis, da installare senza App Store.',
           'website': 'https://appnas.pages.dev', 'iconURL': f'{RAW}/negozio/icona.png', 'tintColor': '003b5c', 'apps': apps, 'news': []}
(base / 'negozio' / 'apps.json').write_text(json.dumps(negozio, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
print(len(apps), 'app nel negozio')
