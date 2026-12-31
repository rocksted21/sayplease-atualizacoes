#!/bin/bash
S="$PWD/saida/$1-$2-$3"; X=(); [ "$3" = vulkan ] && X=(--rendering-driver vulkan)
 mkdir -p "$S"; exec > "$S/relato.txt" 2>&1
V="/Volumes/Say Please"; APOIO="$HOME/Library/Application Support/Godot/app_userdata"
titulo() { echo; echo "=================== $* ($SECONDS s)"; }
foto() { screencapture -x "$S/$1.png" && sips -Z 1280 -s format jpeg -s formatOptions 70 "$S/$1.png" --out "$S/$1.jpg" >/dev/null 2>&1; rm -f "$S/$1.png"; }
espia() { sudo sample "$1" 4 -mayDie -file /tmp/espia.txt >/dev/null 2>&1; echo "--- espia $2"; sudo cp /tmp/espia.txt "$S/espia-${2// /}.txt"; sudo chmod 644 "$S/"*.txt; ps -Ao pid,%cpu,rss,comm -r | head -6; }
titulo SISTEMA; sw_vers; uname -m; sysctl -n machdep.cpu.brand_string hw.ncpu
hdiutil verify SayPlease.dmg 2>&1 | tail -2; hdiutil attach SayPlease.dmg -readonly -noautoopen | tail -2; echo "attach $?"
if [ "$2" = jogador ]; then
	open "$V"; sleep 5; foto 1-janela; cp -R "$V/Say Please.app" /Applications/; osascript -e 'tell application "Finder" to close every window'
	open "/Applications/Say Please.app" --args "${X[@]}"; sleep 9; foto 2-baixando
	for i in $(seq 1 40); do sleep 4; [ -f "$APOIO/Arena Mecha/jogo/estado.json" ] && break; done; echo "baixou em $((i * 4 + 9)) s"; sleep 45; foto 3-menu
	cat > /tmp/tecla.swift <<'X'
import CoreGraphics
import Foundation
let k = CGKeyCode(Int(CommandLine.arguments[1])!)
for baixo in [true, false] { CGEvent(keyboardEventSource: nil, virtualKey: k, keyDown: baixo)!.post(tap: .cghidEventTap); usleep(90000) }
X
	swiftc -O /tmp/tecla.swift -o /tmp/tecla; t() { /tmp/tecla "$1"; sleep "${2:-1}"; }
	osascript -e 'tell application "Say Please" to activate'; sleep 1; t 36 3; foto 4-enter; t 36 3; foto 4b-enter
	for n in $(seq 1 16); do t 49 2; t 36 2; sleep 16; foto 5-jogo-$n; done          # espaço e enter passam as cenas do começo
	P=$(pgrep -x "Say Please" | head -1); espia "$P" jogo; N="Arena Mecha"
else
	mkdir -p /tmp/t /tmp/www; ditto -x -k mac-teste.zip /tmp/t; git clone -q --depth 1 -b main https://github.com/rocksted21/sayplease-atualizacoes.git /tmp/base
	mv /tmp/base/blocos /tmp/www/blocos; cp blocos/*.bin /tmp/www/blocos/; cp version-teste.json /tmp/www/version.json
	(cd /tmp/www && python3 -m http.server 8099 --bind 127.0.0.1 >/tmp/http.txt 2>&1 &)
	J="/tmp/t/Say Please.app/Contents/MacOS/Say Please"; N="Say Please teste"
	"$J" --headless --audio-driver Dummy -- --sem-save --teste --so=nome >/dev/null 2>&1; for i in $(seq 1 40); do sleep 3; pgrep -x "Say Please" >/dev/null || break; done; echo "pronto $SECONDS"
	"$J" "${X[@]}" --audio-driver Dummy --resolution 1280x720 -- --sem-save --robo=1 --missao=cidade_grande --fotos=4,12,25 >/tmp/robo.txt 2>&1 & p=$!
	for n in $(seq 1 9); do sleep 40; kill -0 $p 2>/dev/null || break; foto cidade-$n; { [ $n = 1 ] || [ $n = 4 ] || [ $n = 9 ]; } && espia $p "$((n * 40)) s"; done; kill $p 2>/dev/null; sleep 1
	grep -v '^$' /tmp/robo.txt | cut -c1-240 | awk '!v[$0]++' | head -60
	for f in "$APOIO/$N/fotos/"*.png; do [ -f "$f" ] && sips -Z 1280 -s format jpeg -s formatOptions 70 "$f" --out "$S/dentro-$(basename "$f" .png).jpg" >/dev/null; done
fi
titulo REGISTROS; for f in "$APOIO/$N/"quadros*.txt "$APOIO/$N/"*.log "$APOIO/$N/"carga*; do [ -f "$f" ] && { echo "--- $f"; tail -45 "$f" | cut -c1-240; }; done; ls -la "$APOIO/$N"; for f in ~/Library/Logs/DiagnosticReports/Say*.ips; do [ -f "$f" ] && { echo "--- $f"; python3 - "$f" <<"PY"
import json,sys
t=open(sys.argv[1]).read().split("\n",1)[1]; d=json.loads(t); im=d["usedImages"]
print(d.get("exception"),d.get("termination"),d.get("asi"))
for q in d["threads"]:
    if q.get("triggered"):
        for f in q["frames"][:22]: print("  ",im[f["imageIndex"]].get("name"),f.get("symbol"),hex(f["imageOffset"]))
PY
}; done; for f in "$APOIO/$N/logs/"*; do echo "--- $f"; grep -v "^$" "$f" | cut -c1-200 | awk '!v[$0]++' | grep -v "autoload\|Failed loading\|Attempt to open\|at: " | head -30; done
titulo FIM
