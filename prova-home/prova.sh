#!/bin/bash
# bash prova-home/prova.sh <prova>…   lancia quelle prove sul finto iPhone e ne stampa le parole.
# Chi non ha detto «in fondo» è rosso anche se per XCTest è riuscita: si è fermata a metà, e dell'app non dice niente.
cd "$(dirname "$0")" || exit 1; f=$(mktemp); t=(); for p in "$@"; do t+=("-only-testing:SchermataHome/SchermataHome/$p"); done
xcodebuild test-without-building -project ProvaHome.xcodeproj -scheme Prova -destination "platform=iOS Simulator,id=$UDID" -derivedDataPath dd "${t[@]}" > "$f" 2>&1; e=$?
mkdir -p /tmp/schermata; cp "$f" "/tmp/schermata/xctest-$1.txt" # dice anche a che secondo è partito ogni tocco
grep -E "error:|XCTAssert|Test Case|Executed|PAROLE" "$f" | sort -u
for p in "$@"; do grep -qE "PAROLE in fondo: $p\$|error: .*$p\]" "$f" || { echo "error: $p si è fermata a metà: non dice niente dell'app, va rilanciata"; e=1; }; done
exit $e
