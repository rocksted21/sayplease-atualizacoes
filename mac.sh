#!/bin/bash
# Prova o DMG e o jogo num Mac de verdade. Tudo que sai vai para saida/<sistema>/.
S="$PWD/saida/$1"; mkdir -p "$S"; exec > "$S/relato.txt" 2>&1
RAIZ="$PWD"; V="/Volumes/Say Please"; APOIO="$HOME/Library/Application Support/Godot/app_userdata"
titulo() { echo; echo "=================== $*"; }
foto() { screencapture -x "$S/$1.png" && sips -Z 1280 -s format jpeg -s formatOptions 70 "$S/$1.png" --out "$S/$1.jpg" >/dev/null 2>&1; rm -f "$S/$1.png"; }

titulo SISTEMA; sw_vers; uname -m; sysctl -n machdep.cpu.brand_string hw.memsize; system_profiler SPDisplaysDataType | head -20
titulo DMG; xattr -w com.apple.quarantine "0083;65920000;Safari;" SayPlease.dmg
hdiutil verify SayPlease.dmg 2>&1 | tail -3
hdiutil attach SayPlease.dmg -readonly -noautoopen; echo "attach $?"
DEV=$(diskutil info "$V" | sed -n 's/.*Device Node: *//p'); echo "$DEV"; ls -laR "$V" | head -70
sudo fsck_hfs -fn "${DEV/disk/rdisk}"; echo "fsck $?"
titulo ASSINATURA; codesign --verify --deep --strict --verbose=2 "$V/Say Please.app"; echo "codesign $?"; codesign -dv "$V/Say Please.app"; spctl -a -vv "$V/Say Please.app"; echo "spctl $?"
xattr -l "$V/Say Please.app" | head
titulo JANELA; open "$V"; sleep 8; foto 1-janela-do-dmg

titulo "PRIMEIRA VEZ, COM A TRAVA DO MAC"
rm -rf "$HOME/Desktop/Say Please.app"; cp -R "$V/Say Please.app" "$HOME/Desktop/"; xattr -r -w com.apple.quarantine "0083;65920000;Safari;" "$HOME/Desktop/Say Please.app"
(open "$HOME/Desktop/Say Please.app"; echo "open com a trava: $?") & sleep 12; foto 2-aviso-do-mac
pkill -x CoreServicesUIAgent; pkill -x "Say Please"; rm -rf "$HOME/Desktop/Say Please.app"

titulo "O JOGO DO SITE, COMO UM JOGADOR"
cp -R "$V/Say Please.app" /Applications/; xattr -cr "/Applications/Say Please.app"
osascript -e 'tell application "Finder" to close every window' ; open "/Applications/Say Please.app"; echo "open $?"
sleep 6; foto 3-baixando
for i in $(seq 1 40); do sleep 5; ls "$APOIO/Arena Mecha/jogo" 2>/dev/null | grep -q 'estado.json' && break; done; echo "baixou em $((i * 5 + 6)) s"; ls -la "$APOIO/Arena Mecha/jogo"
sleep 45; foto 4-aberto; ps ax -o pid,rss,%cpu,command | grep "[S]ay Please"
sleep 15; foto 5-aberto
pkill -x "Say Please"; sleep 3
for f in "$APOIO/Arena Mecha/logs/"*; do echo "--- $f"; grep -v '^$' "$f" | cut -c1-240 | awk '!v[$0]++' | head -60; done
ls -t ~/Library/Logs/DiagnosticReports | head; cp ~/Library/Logs/DiagnosticReports/Say* "$S/" 2>/dev/null

titulo "OS TESTES DO JOGO, NO MAC"
mkdir -p /tmp/t /tmp/www; ditto -x -k mac-teste.zip /tmp/t; git clone -q --depth 1 -b main https://github.com/rocksted21/sayplease-atualizacoes.git /tmp/base
mv /tmp/base/blocos /tmp/www/blocos; cp blocos/*.bin /tmp/www/blocos/; cp version-teste.json /tmp/www/version.json
(cd /tmp/www && python3 -m http.server 8099 --bind 127.0.0.1 >/tmp/http.txt 2>&1 &)
J="/tmp/t/Say Please.app/Contents/MacOS/Say Please"
"$J" --headless --audio-driver Dummy -- --sem-save --teste --so=nome > /tmp/n.txt 2>&1
for i in $(seq 1 30); do sleep 3; pgrep -x "Say Please" >/dev/null || break; done; ls -la "$APOIO/Say Please teste/jogo"
for s in nome cidade postos prologo; do ("$J" --headless --audio-driver Dummy --fixed-fps 60 -- --sem-save --teste --so=$s > "/tmp/s_$s.txt" 2>&1 & p=$!; (sleep 200; kill $p 2>/dev/null) & wait $p); echo "== $s"; grep "TESTE\|ERRO " "/tmp/s_$s.txt" | tail -4; grep -h "ERROR" "/tmp/s_$s.txt" | sort | uniq -c | sort -rn | head -6; done

titulo "FOTOS DE DENTRO DO JOGO"
tira() { nome=$1; shift; "$J" --audio-driver Dummy -- --sem-save "$@" > "/tmp/f_$nome.txt" 2>&1 & p=$!; for i in $(seq 1 45); do sleep 2; kill -0 $p 2>/dev/null || break; [ $i = 20 ] && foto "7-tela-$nome"; done; kill $p 2>/dev/null; echo "== $nome"; grep -v '^$' "/tmp/f_$nome.txt" | cut -c1-220 | awk '!v[$0]++' | head -25; }
tira hangar --foto=hangar
tira robo --robo=1 --missao=cidade_grande --fotos=6,20,40
i=0; for f in "$APOIO/Say Please teste/fotos/"*.png; do i=$((i + 1)); sips -Z 1280 -s format jpeg -s formatOptions 70 "$f" --out "$S/8-$(basename "$f" .png).jpg" >/dev/null; done
hdiutil detach "$V" -force; du -sh "$S"
