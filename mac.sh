#!/bin/bash
S="$PWD/saida/$1"; rm -rf "$S"; mkdir -p "$S"; exec > "$S/variantes.txt" 2>&1
python3 variantes.py
exec > "$S/relato.txt" 2>&1
V="/Volumes/Say Please"; APOIO="$HOME/Library/Application Support/Godot/app_userdata"
titulo() { echo; echo "=================== $* ($SECONDS s)"; }
foto() { screencapture -x "$S/$1.png" && sips -Z 1280 -s format jpeg -s formatOptions 70 "$S/$1.png" --out "$S/$1.jpg" >/dev/null 2>&1; rm -f "$S/$1.png"; }
titulo SISTEMA; sw_vers; uname -m; sysctl -n machdep.cpu.brand_string
titulo DMG; xattr -w com.apple.quarantine "0083;65920000;Safari;" SayPlease.dmg
hdiutil attach SayPlease.dmg -readonly -noautoopen; echo "attach $?"; ls -laR "$V" | head -60
DEV=$(diskutil info "$V" | sed -n 's/.*Device Node: *//p'); sudo fsck_hfs -fn "${DEV/disk/rdisk}"; echo "fsck $?"
titulo ASSINATURA; codesign --verify --deep --strict --verbose=2 "$V/Say Please.app"; echo "codesign $?"; codesign -dv "$V/Say Please.app"; spctl -a -vv "$V/Say Please.app"; echo "spctl $?"; xattr -l "$V/Say Please.app" | head
titulo JANELA; open "$V"; sleep 8; foto 1-janela-do-dmg
titulo "PRIMEIRA VEZ, COM A TRAVA DO MAC"
cp -R "$V/Say Please.app" "$HOME/Desktop/"; xattr -r -w com.apple.quarantine "0083;65920000;Safari;" "$HOME/Desktop/Say Please.app"
(open "$HOME/Desktop/Say Please.app"; echo "open com a trava: $?") & sleep 12; foto 2-aviso-do-mac
pkill -x CoreServicesUIAgent; pkill -x "Say Please"; rm -rf "$HOME/Desktop/Say Please.app"
titulo "O JOGO DO SITE, COMO UM JOGADOR"
cp -R "$V/Say Please.app" /Applications/; xattr -cr "/Applications/Say Please.app"; osascript -e 'tell application "Finder" to close every window'
open "/Applications/Say Please.app"; echo "open $?"; sleep 7; foto 3-baixando
for i in $(seq 1 40); do sleep 4; [ -f "$APOIO/Arena Mecha/jogo/estado.json" ] && break; done; echo "baixou em $((i * 4 + 7)) s"; ls -la "$APOIO/Arena Mecha/jogo"
for n in 4 5 6 7; do sleep 40; foto $n-aberto; done; ps ax -o pid,rss,%cpu,command | grep "[S]ay Please"
pkill -x "Say Please"; sleep 2; for f in "$APOIO/Arena Mecha/logs/"*; do echo "--- $f"; grep -v '^$' "$f" | cut -c1-240 | awk '!v[$0]++' | head -40; done; ls ~/Library/Logs/DiagnosticReports | grep -i say
titulo "DENTRO DA CIDADE"
mkdir -p /tmp/t /tmp/www; ditto -x -k mac-teste.zip /tmp/t; git clone -q --depth 1 -b main https://github.com/rocksted21/sayplease-atualizacoes.git /tmp/base
mv /tmp/base/blocos /tmp/www/blocos; cp blocos/*.bin /tmp/www/blocos/; cp version-teste.json /tmp/www/version.json
(cd /tmp/www && python3 -m http.server 8099 --bind 127.0.0.1 >/tmp/http.txt 2>&1 &)
J="/tmp/t/Say Please.app/Contents/MacOS/Say Please"; T="$APOIO/Say Please teste"
"$J" --headless --audio-driver Dummy -- --sem-save --teste --so=nome >/dev/null 2>&1; for i in $(seq 1 30); do sleep 3; pgrep -x "Say Please" >/dev/null || break; done
"$J" --audio-driver Dummy --resolution 1280x720 -- --sem-save --robo=1 --missao=cidade_grande --fotos=4,12,25 >/dev/null 2>&1 & p=$!
for n in 1 2 3 4 5 6; do sleep 35; kill -0 $p 2>/dev/null || break; foto 8-cidade-$n; done; kill $p 2>/dev/null; sleep 1
grep -v '^$' "$T/logs/godot.log" | cut -c1-240 | awk '!v[$0]++' | head -50
for f in "$T/fotos/"*.png; do [ -f "$f" ] && sips -Z 1280 -s format jpeg -s formatOptions 70 "$f" --out "$S/9-$(basename "$f" .png).jpg" >/dev/null; done
titulo FIM; hdiutil detach "$V" -force
