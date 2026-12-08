# flow JSON -> Markdown (front matter with one JSON object per step + numbered, readable script)
# args: $names (screen id -> name)
def pct: (. * 100 | floor | tostring) + "%";
def nm($id): (if $id == null then "?" else ($names[$id] // $id) end);
def dirname: {"down":"para baixo","up":"para cima","left":"para a esquerda","right":"para a direita"}[.] // "";
def verb($fresh): {"launch": (if $fresh then "Abrir o app do zero" else "Abrir o app" end), "tap":"tocar", "longpress":"tocar e segurar",
  "doubletap":"tocar duas vezes", "type":"digitar", "back":"voltar", "scroll":"rolar", "drag":"arrastar", "pinch":"pinçar",
  "home":"sair para a tela inicial do aparelho", "auto":"(mudou sozinha)", "system":"gesto do sistema", "key":"tecla", "wait":"esperar"}[.] // .;
def swipe: if .start and .end then " \(.dir | dirname), de (\(.start[0]|pct), \(.start[1]|pct)) a (\(.end[0]|pct), \(.end[1]|pct)) da tela em \(.ms // 0) ms" else "" end;
def what:
  if (.action | test("^(tap|longpress|doubletap)$")) then
    if .target then " \"\(.via // .target.label // "")\" (\(.target.kind // "elemento")\(if .target.rid then ", #" + .target.rid elif .target.path then ", árvore " + .target.path else "" end))"
    elif .point then " no ponto (\(.point[0]|pct), \(.point[1]|pct)) da tela, sem componente"
    else " \"\(.via // "")\"" end
  elif (.action == "scroll" or .action == "drag") then
    if .start then swipe + ((.in // .target) as $w | if $w then " (em \($w.kind // "") \($w.label // $w.rid // $w.path // ""))" else "" end)
    else " " + (.dir | dirname) end
  elif .action == "type" then " em \"\(.field // "")\": " + (if .secret then "**** (segredo `\(.secret)`)" else "\"\(.text // "")\"" end)
  elif .action == "pinch" then " (\(.zoom // "?"))"
  elif .action == "key" then " \(.via // "")"
  else "" end;
"---",
"flow: \(.id)", "name: \(.name | tojson)", "app: \(.app)", "platform: \(.platform)", "device: \(.device)",
"started: \(.started | tojson)", "finished: \(.finished | tojson)", "fresh_start: \(.fresh)", "recorded_by: \(.by)",
"steps:",
(.steps[] | "  - " + tojson),
"---", "", "# Roteiro: \(.name // .id)", "",
(.fresh as $fresh | .steps | to_entries[] | .key as $i | .value |
  if .action == "launch" then "\($i + 1). \(.action | verb($fresh)) → **\(nm(.to))**"
  else "\($i + 1). Em **\(nm(.from))**, \(.action | verb($fresh))\(what)\(if .to != .from then " → **" + nm(.to) + "**" else "" end)\(if .to_by == "mapa" then " _(pelo mapa)_" else "" end)\(if .uncertain then " _(incerto)_" else "" end)\(if .note then " — " + .note else "" end)"
  end),
"", "Refazer sozinho: `navloom replay \(.id)` · ir direto ao fim: `navloom goto \(.steps[-1].to)`", ""
