#!/bin/bash
# Prova ogni app su un finto iPhone: primo avvio con la rete, secondo con il sito irraggiungibile. Le foto finiscono in foto/.
set -euo pipefail
mkdir -p foto registri
UDID=$(xcrun simctl list devices available -j | python3 -c 'import json,sys; d=json.load(sys.stdin)["devices"]; l=[(k,x["udid"],x["name"]) for k in d if "iOS" in k for x in d[k] if x["name"].startswith("iPhone")]; l.sort(key=lambda t:[int(n) for n in t[0].split("iOS-")[1].split("-")]); print(l[-1][1]); print(l[-1][0].split(".")[-1], l[-1][2], file=sys.stderr)')
xcrun simctl boot "$UDID" || true; xcrun simctl bootstatus "$UDID" -b > /dev/null
esito() { # nome fase: lancia l'app e aspetta la riga ESITO
  local id=$1 fase=$2 log=registri/$1-$2.txt; : > "$log"
  SIMCTL_CHILD_PROVA_JS="$(cat "app/$id/prova.js")" SIMCTL_CHILD_PROVA_FASE=$fase xcrun simctl launch --console-pty "$UDID" "it.nas.$id" > "$log" 2>&1 &
  local pid=$!; for _ in $(seq 1 150); do grep -q ESITO "$log" && break; sleep 1; done
  sleep 1; xcrun simctl io "$UDID" screenshot "foto/$id-$fase.png" > /dev/null 2>&1 || true
  echo "$id, $fase: $(grep -m1 ESITO "$log" || echo 'nessun esito')"
  xcrun simctl terminate "$UDID" "it.nas.$id" || true; wait $pid 2>/dev/null || true
  grep -q 'ESITO.*"ok":true' "$log"
}
for d in lavoro/*/; do
  id=$(basename "$d"); ospite=$(python3 -c "import json;from urllib.parse import urlparse;print(urlparse(json.load(open('app/$id/app.json'))['indirizzo']).hostname)")
  (cd "$d" && xcodegen generate -q)
  xcodebuild -project "$d/App.xcodeproj" -scheme App -configuration Debug -sdk iphonesimulator -destination "platform=iOS Simulator,id=$UDID" -derivedDataPath "sim/$id" CODE_SIGNING_ALLOWED=NO build > "registri/$id-costruzione.txt" 2>&1 || { tail -40 "registri/$id-costruzione.txt"; exit 1; }
  grep -iE "warning:.*(nearly matches|App.swift)" "registri/$id-costruzione.txt" || true
  xcrun simctl install "$UDID" "$(ls -d sim/$id/Build/Products/Debug-iphonesimulator/*.app)"
  [ -f "app/$id/prova.js" ] || { echo "$id: nessuna prova"; continue; }
  esito "$id" rete
  if grep -q "'link'" "app/$id/prova.js"; then
    link="$id://apri?k=abcdefghijklmnopqrstuvwxyz"
    # sul finto iPhone nessuno può toccare «Apri» nella conferma di iOS: si approva prima
    xcrun simctl spawn "$UDID" defaults write com.apple.launchservices.schemeapproval "com.apple.CoreSimulator.CoreSimulatorBridge-->$id" "it.nas.$id" || true
    ( sleep 12; xcrun simctl openurl "$UDID" "$link" || true ) &
    if ! esito "$id" link; then
      echo "$id: iOS ha chiesto conferma lo stesso, provo il link da dentro l'app"
      export SIMCTL_CHILD_PROVA_LINK="$link"; esito "$id" link; unset SIMCTL_CHILD_PROVA_LINK
    fi
  fi
  sudo cp /etc/hosts /tmp/hosts; printf '127.0.0.1 %s\n::1 %s\n' "$ospite" "$ospite" | sudo tee -a /etc/hosts > /dev/null; sudo dscacheutil -flushcache; sudo killall -HUP mDNSResponder; sleep 2
  if curl -s -m 5 -o /dev/null "https://$ospite/"; then echo "il sito risponde ancora: la prova senza rete non vale"; exit 1; fi
  r=0; esito "$id" senza || r=1
  sudo cp /tmp/hosts /etc/hosts; sudo dscacheutil -flushcache; sudo killall -HUP mDNSResponder; [ $r = 0 ]
done
