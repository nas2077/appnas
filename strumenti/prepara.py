"""Prepara il progetto iPhone di ogni app: python3 strumenti/prepara.py <numero di build>  ->  lavoro/<id>/
Legge app/<id>/app.json e app/<id>/icona.png (1024x1024, senza trasparenza)."""
import json, re, shutil, struct, sys
from pathlib import Path
from urllib.parse import urlparse

base = Path(__file__).resolve().parent.parent
build = sys.argv[1] if len(sys.argv) > 1 else '1'
lavoro = base / 'lavoro'
shutil.rmtree(lavoro, ignore_errors=True)

for cartella in sorted((base / 'app').iterdir()):
    a = json.loads((cartella / 'app.json').read_text(encoding='utf-8'))
    ospite = urlparse(a['indirizzo']).hostname
    assert re.fullmatch(r'[a-z][a-z0-9]{1,30}', a['id']) and a['id'] == cartella.name, f'id non valido: {a["id"]}'
    assert a['indirizzo'].startswith('https://') and ospite, 'serve un indirizzo https'
    icona = (cartella / 'icona.png').read_bytes()
    w, h, _, tipo = struct.unpack('>IIBB', icona[16:26])
    assert (w, h) == (1024, 1024) and tipo == 2, 'icona.png deve essere 1024x1024 senza trasparenza'

    d = lavoro / a['id']
    s, x = d / 'Sorgenti', d / 'Sorgenti' / 'Assets.xcassets'
    (x / 'AppIcon.appiconset').mkdir(parents=True)
    (x / 'Sfondo.colorset').mkdir()
    shutil.copy(base / 'guscio' / 'App.swift', s / 'App.swift')
    (x / 'AppIcon.appiconset' / 'icona.png').write_bytes(icona)
    info = {'info': {'author': 'xcode', 'version': 1}}
    (x / 'Contents.json').write_text(json.dumps(info))
    (x / 'AppIcon.appiconset' / 'Contents.json').write_text(json.dumps({'images': [{'filename': 'icona.png', 'idiom': 'universal', 'platform': 'ios', 'size': '1024x1024'}], **info}))
    r, g, b = (a['sfondo'][i:i + 2] for i in (1, 3, 5))
    (x / 'Sfondo.colorset' / 'Contents.json').write_text(json.dumps({'colors': [{'idiom': 'universal', 'color': {'color-space': 'srgb', 'components': {'alpha': '1.000', 'red': f'0x{r}', 'green': f'0x{g}', 'blue': f'0x{b}'}}}], **info}))

    progetto = {
        'name': 'App',
        'options': {'bundleIdPrefix': 'it.nas', 'deploymentTarget': {'iOS': '16.0'}, 'createIntermediateGroups': True},
        'settings': {'base': {'SWIFT_VERSION': '5.0', 'CODE_SIGNING_ALLOWED': 'NO', 'CODE_SIGNING_REQUIRED': 'NO', 'CODE_SIGN_IDENTITY': ''}},
        'targets': {'App': {
            'type': 'application', 'platform': 'iOS', 'sources': ['Sorgenti'],
            'info': {'path': 'Info.plist', 'properties': {
                'CFBundleDisplayName': a['nome'], 'CFBundleName': a['nome'],
                'CFBundleShortVersionString': f'1.0.{build}', 'CFBundleVersion': build,
                'Indirizzo': a['indirizzo'], 'WKAppBoundDomains': [ospite],
                'CFBundleURLTypes': [{'CFBundleURLName': f'it.nas.{a["id"]}', 'CFBundleURLSchemes': [a['id']]}],
                'UILaunchScreen': {'UIColorName': 'Sfondo'},
                'UIApplicationSceneManifest': {'UIApplicationSupportsMultipleScenes': False},
                'UIUserInterfaceStyle': 'Dark' if a.get('scuro') else 'Light',
                'UISupportedInterfaceOrientations': ['UIInterfaceOrientationPortrait'],
                'UISupportedInterfaceOrientations~ipad': ['UIInterfaceOrientationPortrait', 'UIInterfaceOrientationPortraitUpsideDown', 'UIInterfaceOrientationLandscapeLeft', 'UIInterfaceOrientationLandscapeRight'],
                'ITSAppUsesNonExemptEncryption': False}},
            'settings': {'base': {'PRODUCT_BUNDLE_IDENTIFIER': f'it.nas.{a["id"]}', 'PRODUCT_NAME': a['nome'], 'ASSETCATALOG_COMPILER_APPICON_NAME': 'AppIcon', 'TARGETED_DEVICE_FAMILY': '1,2'}}}},
        'schemes': {'App': {'build': {'targets': {'App': 'all'}}}},
    }
    (d / 'project.yml').write_text(json.dumps(progetto, indent=1, ensure_ascii=False), encoding='utf-8')
    print(a['id'], '->', a['indirizzo'])
