#!/bin/bash
# rodada final 2: o DMG de verdade, com o jogo de verdade que está no ar. $1 sistema, $2 pasta de saída
S="$PWD/saida/$2"; mkdir -p "$S"; exec > "$S/relato.txt" 2>&1
APOIO="$HOME/Library/Application Support/Godot/app_userdata/Arena Mecha"; A="/Applications/Say Please.app"
foto() { screencapture -x "$S/$1.png" && sips -Z 1280 -s format jpeg -s formatOptions 70 "$S/$1.png" --out "$S/$1.jpg" >/dev/null 2>&1; rm -f "$S/$1.png"; }
sw_vers; hdiutil verify SayPlease.dmg 2>&1 | tail -1; hdiutil attach SayPlease.dmg; echo "attach $?"; ls -la "/Volumes/Say Please"; sleep 5; foto 0-dmg
cp -R "/Volumes/Say Please/Say Please.app" /Applications/; hdiutil detach "/Volumes/Say Please" >/dev/null; codesign --verify --deep --strict --verbose=1 "$A"; echo "codesign $?"; lipo -archs "$A/Contents/MacOS/"*
cat > /tmp/tecla.swift <<'E'
import CoreGraphics
import Foundation
let k = CGKeyCode(Int(CommandLine.arguments[1])!); let t = CommandLine.arguments.count > 2 ? UInt32(Double(CommandLine.arguments[2])! * 1000000) : 90000
CGEvent(keyboardEventSource: nil, virtualKey: k, keyDown: true)!.post(tap: .cghidEventTap); usleep(t); CGEvent(keyboardEventSource: nil, virtualKey: k, keyDown: false)!.post(tap: .cghidEventTap)
E
swiftc -O /tmp/tecla.swift -o /tmp/tecla
T0=$SECONDS; open "$A"; sleep 12; foto 1-baixando; for i in $(seq 1 90); do sleep 2; E=$(find "$HOME/Library/Application Support/Godot" -name estado.json 2>/dev/null | head -1); [ -n "$E" ] && break; done; echo "baixou em $((SECONDS - T0)) s: $E"; APOIO=$(dirname "$(dirname "$E")"); sleep 30; foto 2-menu
D="$APOIO/quadros.txt"
osascript -e 'tell application "Say Please" to activate'; sleep 1; /tmp/tecla 36; T0=$SECONDS; echo "NOVO JOGO"
PRONTO=0
for n in $(seq -w 1 60); do sleep 10; [ $((10#$n % 3)) = 0 ] && foto "3-jogo-$n"
	P=$(pgrep -x "Say Please" | head -1); [ -z "$P" ] && { echo "FECHOU SOZINHO aos $((SECONDS - T0)) s"; sleep 12; foto 3-fechou; break; }
	echo "$((SECONDS - T0)) s: cpu $(ps -o %cpu= -p $P) $(tail -1 "$D" 2>/dev/null | cut -c1-150)"
	grep -q "^CARREGAMENTO" "$D" && [ $PRONTO -lt 12 ] && /tmp/tecla 53 3
	grep -q "^ENSAIO" "$D" && PRONTO=$((PRONTO + 1))
	if [ $PRONTO -gt 1 ]; then for k in 13 2 13 0; do /tmp/tecla $k 0.8; done; fi
	[ $PRONTO -gt 12 ] && break
done
foto 4-fim; echo "=== quadros"; cut -c1-400 "$D" | tail -70
echo "=== log"; for f in "$APOIO/logs/"*; do echo "--- $f"; grep -v '^$' "$f" | cut -c1-260 | awk '!v[$0]++' | head -60; done
for i in $(ls -t ~/Library/Logs/DiagnosticReports/Say* 2>/dev/null | head -1); do cp "$i" "$S/queda.ips"; done; echo FIM $SECONDS
