#!/bin/bash
# rodada 1798725967
# $1 sistema, $2 placa (metal|vulkan)
S="$PWD/saida/$1-$2"; mkdir -p "$S"; exec > "$S/relato.txt" 2>&1
APOIO="$HOME/Library/Application Support/Godot/app_userdata/Say Please teste"; A="/Applications/Say Please.app"; X=(); [ "$2" = vulkan ] && X=(--rendering-driver vulkan)
foto() { screencapture -x "$S/$1.png" && sips -Z 1280 -s format jpeg -s formatOptions 70 "$S/$1.png" --out "$S/$1.jpg" >/dev/null 2>&1; rm -f "$S/$1.png"; }
sw_vers; sysctl -n hw.ncpu; echo "driver ${X[*]}"
ditto -x -k mac-teste.zip /Applications/; plutil -p "$A/Contents/Info.plist" | grep -A3 LSEnv; codesign --verify --deep --strict --verbose=1 "$A"; echo "codesign $?"; lipo -archs "$A/Contents/MacOS/Say Please"
mkdir -p /tmp/www; git clone -q --depth 1 -b main https://github.com/rocksted21/sayplease-atualizacoes.git /tmp/base; mv /tmp/base/blocos /tmp/www/blocos; cp blocos/*.bin /tmp/www/blocos/; cp version-teste.json /tmp/www/version.json
(cd /tmp/www && python3 -m http.server 8099 --bind 127.0.0.1 >/tmp/http.txt 2>&1 &)
cat > /tmp/tecla.swift <<'X'
import CoreGraphics
import Foundation
let k = CGKeyCode(Int(CommandLine.arguments[1])!)
for baixo in [true, false] { CGEvent(keyboardEventSource: nil, virtualKey: k, keyDown: baixo)!.post(tap: .cghidEventTap); usleep(90000) }
X
swiftc -O /tmp/tecla.swift -o /tmp/tecla
open "$A" --args "${X[@]}"; for i in $(seq 1 60); do sleep 2; [ -f "$APOIO/jogo/estado.json" ] && break; done; echo "baixou $SECONDS s"; sleep 35; foto 1-menu
osascript -e 'tell application "Say Please" to activate'; sleep 1; /tmp/tecla 36; T0=$SECONDS; echo "NOVO JOGO aos $T0 s"
D="$APOIO/quadros.txt"
PRONTO=0
for n in $(seq -w 1 70); do sleep 10; [ $((10#$n % 3)) = 0 ] && foto "2-jogo-$n"
	if [ $((10#$n)) -gt 3 ] && [ $((10#$n)) -lt 40 ]; then /tmp/tecla 36; sleep 1; /tmp/tecla 49; fi
	P=$(pgrep -x "Say Please" | head -1); [ -z "$P" ] && { echo "FECHOU SOZINHO aos $((SECONDS - T0)) s"; sleep 12; foto 2-fechou; break; }; echo "$((SECONDS - T0)) s: cpu $(ps -o %cpu= -p $P) mem $(ps -o rss= -p $P) compilador $(ps -Ao %cpu,comm | grep MTLCompiler | awk '{s+=$1} END {print s}') $(tail -1 "$D" 2>/dev/null | cut -c1-150)"
	if [ "$n" = 12 ] || [ "$n" = 40 ]; then sudo sample $P 3 -mayDie -file /tmp/e.txt >/dev/null 2>&1; sudo cp /tmp/e.txt "$S/espia-$n.txt"; sudo chmod 644 "$S/espia-$n.txt"; fi
	grep -q "^ENSAIO" "$D" && PRONTO=$((PRONTO + 1)); [ $PRONTO -gt 8 ] && break
	[ $SECONDS -gt 900 ] && break
done
cp "$D" /tmp/q1.txt
if [ $PRONTO -gt 0 ]; then echo "=== segunda vez"; pkill -x "Say Please"; sleep 4; open "$A"; sleep 30; foto 4-menu; osascript -e 'tell application "Say Please" to activate'; sleep 1; /tmp/tecla 36; T0=$SECONDS
	for n in $(seq -w 1 24); do sleep 8; [ $((10#$n % 2)) = 0 ] && foto "5-jogo-$n"; echo "$((SECONDS - T0)) s: $(tail -1 "$D" | cut -c1-150)"; [ $SECONDS -gt 1200 ] && break; done; fi
foto 3-fim; echo "=== quadros da primeira"; cut -c1-400 /tmp/q1.txt | head -90; echo "=== da segunda"; cut -c1-400 "$D" | head -60; echo ...; tail -30 "$D" | cut -c1-300
echo "=== log"; for f in "$APOIO/logs/"*; do echo "--- $f"; grep -v '^$' "$f" | cut -c1-260 | awk '!v[$0]++' | grep -v "autoload\|Failed loading\|Attempt to open\|  at: " | head -70; done
ls ~/Library/Logs/DiagnosticReports | grep -i say
for i in $(ls -t ~/Library/Logs/DiagnosticReports/Say* 2>/dev/null | head -1); do cp "$i" "$S/queda.ips"; done; echo FIM $SECONDS
