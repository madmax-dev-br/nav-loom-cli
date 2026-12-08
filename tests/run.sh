#!/usr/bin/env bash
# Offline tests: the awk parts on real Android captures, and the CLI against a fake adb.
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
LIB="$ROOT/lib"; FX="$ROOT/tests/fixtures"
T=$(mktemp -d "${TMPDIR:-/tmp}/navloom-test.XXXXXX")
trap 'rm -rf "$T"' EXIT
pass=0; fail=0
ok() { pass=$((pass + 1)); printf '  ok  %s\n' "$1"; }
ko() { fail=$((fail + 1)); printf '  FALHOU  %s\n%s\n' "$1" "${2:-}"; }
check() { if eval "$2"; then ok "$1"; else ko "$1" "${3:-}"; fi; }
xawk() { LC_ALL=C awk -f "$LIB/common.awk" "$@"; }
cap() { { echo "@@T0 100.0"; echo "@@T1 102.3"; echo "@@XML"; cat "$FX/android-$1.xml"; } > "$T/$1.txt"; xawk -v W=1080 -v H=2400 -f "$LIB/parse.awk" "$T/$1.txt" > "$T/$1.scr"; }

echo "parse.awk"
cap entrar; cap reserva
check "cabeçalho da tela de login" '[ "$(awk -F"\t" "\$2==\"header\"{print \$3}" $T/entrar.scr)" = Entrar ]'
check "campo de senha marcado" 'grep -q "	Senha	.*	password	" $T/entrar.scr'
check "botão com chave estável" 'grep -q "	button:entrar	Entrar	" $T/entrar.scr'
check "tempo de leitura = fim - 0,9 s, com milissegundos" '[ "$(awk -F"\t" "\$2==\"t\"{print \$3}" $T/entrar.scr)" = 101.400 ]'
check "rótulo minúsculo com acento" '[ "$(echo "HISTÓRICO 12" | LC_ALL=C awk -v FN=norm -f $LIB/common.awk -f $LIB/fn.awk)" = "histórico #" ]'
check "slug sem acento" '[ "$(echo "Situação: confirmada" | LC_ALL=C awk -v FN=slug -v ARG=x -f $LIB/common.awk -f $LIB/fn.awk)" = situacao-confirmada ]'

echo "find.awk"
check "toque pelo texto" '[ "$(xawk -v MODE=resolve -v Q=entrar -f $LIB/find.awk $T/entrar.scr | cut -f5)" = button:entrar ]'
check "componente pela chave gravada" '[ "$(xawk -v MODE=target -v KEY=button:entrar -f $LIB/find.awk $T/entrar.scr | cut -f2)" = e6 ]'
check "componente pelo caminho na árvore quando a chave mudou" '[ "$(xawk -v MODE=target -v KEY=button:x -v PATHV=0/0/0/0/0/0/0/0/4 -v KIND=button -f $LIB/find.awk $T/entrar.scr | cut -f5)" = button:entrar ]'
check "componente sob o dedo" '[ "$(xawk -v MODE=at -v X=500 -v Y=1000 -v REACH=0 -f $LIB/find.awk $T/entrar.scr | cut -f5)" = button:entrar ]'
check "alcance de 4% perto do botão" '[ "$(xawk -v MODE=at -v X=500 -v Y=1100 -v REACH=43 -f $LIB/find.awk $T/entrar.scr | cut -f5)" = button:entrar ]'

echo "gestures.awk"
cat > "$T/touch.raw" <<'EOF'
add device 1: /dev/input/event2
[ 1000.100000] /dev/input/event2: EV_ABS       ABS_MT_TRACKING_ID   00000010
[ 1000.100000] /dev/input/event2: EV_ABS       ABS_MT_POSITION_X    000001f4
[ 1000.100000] /dev/input/event2: EV_ABS       ABS_MT_POSITION_Y    000003e8
[ 1000.150000] /dev/input/event2: EV_ABS       ABS_MT_TRACKING_ID   ffffffff
[ 1002.000000] /dev/input/event2: EV_ABS       ABS_MT_TRACKING_ID   00000011
[ 1002.000000] /dev/input/event2: EV_ABS       ABS_MT_POSITION_Y    00000708
[ 1002.050000] /dev/input/event2: EV_ABS       ABS_MT_POSITION_Y    00000500
[ 1002.100000] /dev/input/event2: EV_ABS       ABS_MT_POSITION_Y    00000300
[ 1002.120000] /dev/input/event2: EV_ABS       ABS_MT_TRACKING_ID   ffffffff
[ 1003.000000] /dev/input/event5: EV_KEY       KEY_BACK             UP
EOF
xawk -v DEV=/dev/input/event2 -v W=1080 -v H=2400 -v MAXX=1079 -v MAXY=2399 -f "$LIB/gestures.awk" "$T/touch.raw" > "$T/g.tsv"
check "toque com posição" 'awk -F"\t" "NR==1&&\$1==\"G\"&&\$4==500&&\$5==1000{f=1} END{exit !f}" $T/g.tsv' "$(cat $T/g.tsv)"
check "arrasto herda o X do toque anterior" 'awk -F"\t" "NR==2&&\$4==500&&\$5==1800&&\$7==768{f=1} END{exit !f}" $T/g.tsv' "$(cat $T/g.tsv)"
check "tecla voltar" 'awk -F"\t" "NR==3&&\$1==\"K\"&&\$3==\"KEY_BACK\"{f=1} END{exit !f}" $T/g.tsv'

echo "build.awk"
mkdir -p "$T/map/screens"; : > "$T/map/edges.tsv"
cp "$T/entrar.scr" "$T/c1.scr"; cp "$T/reserva.scr" "$T/c2.scr"
printf '999.0\t998\t999.9\t%s\tentrar\t0\t0\n1001.0\t1000.4\t1001.9\t%s\treserva\t0\t0\n' "$T/c1.scr" "$T/c2.scr" > "$T/caps.tsv"
printf 'G\t1000.100\t1000.150\t500\t1000\t500\t1000\t0\t\t\t\t\n' > "$T/g2.tsv"
xawk -v CAPS="$T/caps.tsv" -v GEST="$T/g2.tsv" -v EDGES="$T/map/edges.tsv" -v DIR="$T/map" -v W=1080 -v H=2400 -v START=998 -v SETTLE=0.25 -f "$LIB/build.awk" > "$T/b.out"
check "abriu na tela de login" 'grep -q "^STEP	{\"n\": 1, \"action\": \"launch\", \"to\": \"entrar\"}" $T/b.out' "$(cat $T/b.out)"
check "toque gravado pelo componente, destino capturado" 'grep "^STEP" $T/b.out | sed -n 2p | grep -q "\"target\": {\"key\": \"button:entrar\".*\"path\": \"0/0/0/0/0/0/0/0/4\"" && grep "^STEP" $T/b.out | sed -n 2p | grep -q "\"to\": \"reserva\""' "$(cat $T/b.out)"
check "aresta só para destino capturado" 'grep -q "^EDGE	entrar	tap	button:entrar	Entrar	reserva" $T/b.out'
printf 'G\t1000.100\t1000.150\t20\t200\t20\t200\t0\t\t\t\t\nG\t1000.900\t1001.000\t500\t1800\t520\t700\t0\t\t\t\t\n' > "$T/g3.tsv"
printf 'entrar\ttap\tpt@0.02,0.08\tponto\treserva\t2\n' > "$T/map/edges.tsv"
xawk -v CAPS="$T/caps.tsv" -v GEST="$T/g3.tsv" -v EDGES="$T/map/edges.tsv" -v DIR="$T/map" -v W=1080 -v H=2400 -v START=998 -v SETTLE=0.25 -f "$LIB/build.awk" > "$T/b3.out"
check "sem componente: ponto em fração da tela" 'grep "^STEP" $T/b3.out | sed -n 2p | grep -q "\"point\": \[0.019, 0.083\]"' "$(cat $T/b3.out)"
check "pessoa rápida: destino pelo mapa" 'grep "^STEP" $T/b3.out | sed -n 2p | grep -q "\"to_by\": \"mapa\""' "$(cat $T/b3.out)"
check "arrasto proporcional com duração" 'grep "^STEP" $T/b3.out | sed -n 3p | grep -q "\"start\": \[0.463, 0.75\], \"end\": \[0.481, 0.292\], \"ms\": 100, \"dir\": \"down\""' "$(cat $T/b3.out)"

echo "CLI com adb falso"
export NAVLOOM_ADB="$ROOT/tests/fake-adb" FAKE_STATE="$T/state" NAVLOOM_WAIT=0 NAVLOOM_LAUNCH_WAIT=0 NAVLOOM_MAP="$T/m"
N="$ROOT/bin/navloom"
"$N" init --device fake-1 --app dev.rotaviva.app --no-screenshots > "$T/o1" 2>&1
check "init" 'grep -q "1080x2400" $T/o1' "$(cat $T/o1)"
"$N" rec start --name "Ver reserva" > "$T/o2" 2>&1
check "rec start abre do zero e mostra a tela" 'grep -q "TELA entrar \[NOVA\]" $T/o2' "$(cat $T/o2)"
"$N" tap Entrar > "$T/o3" 2>&1
check "tap leva à reserva" 'grep -q "TELA reserva \[NOVA\]" $T/o3' "$(cat $T/o3)"
"$N" back > "$T/o4" 2>&1
check "back volta e a tela é reconhecida" 'grep -q "TELA entrar " $T/o4 && ! grep -q NOVA $T/o4' "$(cat $T/o4)"
"$N" observe > "$T/o5" 2>&1
check "destino conhecido aparece" 'grep -q "\"Entrar\" → reserva" $T/o5' "$(cat $T/o5)"
"$N" rec stop > "$T/o6" 2>&1
f=$(ls "$T/m/flows/"*.json | head -1)
check "roteiro do agente com 3 passos" '[ "$(jq ".steps | length" $f)" = 3 ] && [ "$(jq -r .by $f)" = agente ]' "$(cat $T/o6; cat $f)"
check "passo de toque com componente" '[ "$(jq -r ".steps[1].target.key" $f)" = button:entrar ]' "$(cat $f)"
check "markdown do roteiro" 'grep -q "Em \*\*Entrar\*\*, tocar \"Entrar\" (button, árvore" ${f%.json}.md' "$(cat ${f%.json}.md)"
"$N" replay "$(jq -r .id $f)" > "$T/o7" 2>&1
check "replay refaz os 3 passos" 'grep -q "REFEITO: 3 passos" $T/o7' "$(cat $T/o7)"
"$N" goto reserva > "$T/o8" 2>&1
check "goto pelo grafo" 'grep -q "TELA reserva" $T/o8' "$(cat $T/o8)"
"$N" name reserva "Detalhe da reserva" > "$T/o9" 2>&1
check "renomear tela atualiza roteiro" 'jq -e ".steps[1].to == \"detalhe-da-reserva\"" $f >/dev/null && [ -f $T/m/screens/detalhe-da-reserva.md ]' "$(cat $T/o9)"
check "ficha da tela em YAML+Markdown" 'grep -q "^screen: entrar" $T/m/screens/entrar.md && grep -q "## Clicáveis" $T/m/screens/entrar.md'

echo "watch build (gravação da pessoa, montada depois)"
W="$T/m/.navloom/watch-teste"; mkdir -p "$W/caps"
printf 'fid=20261208-1200-teste\nname=%q\nfresh=true\nstart=999.0\nstarted=2026-12-08T12:00:00\ndev=/dev/input/event2\nmaxx=1079\nmaxy=2399\nw=1080\nh=2400\n' "teste pessoa" > "$W/meta"
{ echo "@@T0 1000.0"; echo "@@T1 1001.5"; echo "@@XML"; cat "$FX/android-entrar.xml"; } > "$W/caps/1000.0-1.txt"
{ echo "@@T0 1001.2"; echo "@@T1 1002.4"; echo "@@XML"; cat "$FX/android-reserva.xml"; } > "$W/caps/1001.2-2.txt"
head -5 "$T/touch.raw" | sed 's/1000\.1/1000.9/; s/1000\.15/1000.95/' > "$W/touch.raw"
"$N" watch build "$W" > "$T/o10" 2>&1
wf="$T/m/flows/20261208-1200-teste.json"
check "watch: roteiro da pessoa" '[ -f $wf ] && [ "$(jq -r .by $wf)" = humano ] && [ "$(jq -r ".steps[1].target.key" $wf)" = button:entrar ] && [ "$(jq -r ".steps[1].to" $wf)" = detalhe-da-reserva ]' "$(cat $T/o10; cat $wf 2>/dev/null)"

echo
echo "$pass ok, $fail falharam"
[ $fail = 0 ]
