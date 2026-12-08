# Compact view of a screen file (stdin) for the agent.
# vars: SID NEW(0/1) ALL(0/1) EDGES (edges.tsv) TITLE (line before the screen, optional)
BEGIN {
  FS = "\t"
  while ((getline line < EDGES) > 0) {
    split(line, e, "\t")
    if (e[1] == SID) { dest[e[3]] = (e[3] in dest && dest[e[3]] != e[5]) ? dest[e[3]] "|" e[5] : e[5]; if (e[6] + 0 > best[e[3]]) best[e[3]] = e[6] + 0 }
  }
  close(EDGES)
}
$1 == "I" { info[$2] = $3; next }
$1 == "E" {
  n++; eid[n] = $2; kind[n] = $3; act[n] = $4; key[n] = $5; lab[n] = $6; rid[n] = $7; grp[n] = $14; fl[n] = $15; hint[n] = $17
  if (grp[n] != "") { gsize[grp[n]]++; if (grp[n] in gdone) gseen[grp[n]] = gseen[grp[n]] (gseen[grp[n]] == "" ? "" : "|") key[n]; else gdone[grp[n]] = n }
}
END {
  if (TITLE != "") printf "%s  →  ", TITLE
  printf "TELA %s%s  \"%s\"\n", SID, (NEW ? " [NOVA]" : ""), info["header"]
  printf "  activity=%s  tipo=%s  teclado=%s%s\n", info["activity"], info["kind"], (info["kbd"] ? "sim" : "não"), (info["progress"] ? "  carregando" : "")
  if (info["kind"] == "external") print "  FORA DO APP: janela de " info["foreground"] " (feche com back ou com o botão dela)"
  print "CLICÁVEIS (? = não explorado, → = destino conhecido):"
  shown = 0; hidden = 0; tx = ""; ntx = 0; sc = ""
  for (i = 1; i <= n; i++) {
    if (kind[i] == "scroll") { sc = sc "  " eid[i] " " lab[i] (rid[i] != "" ? " #" rid[i] : ""); continue }
    if (act[i] == "") {
      if (kind[i] == "text" || kind[i] == "image") { ntx++; if (ALL || ntx <= 14) tx = tx (tx == "" ? "" : " | ") lab[i] }
      else if (fl[i] ~ /disabled/) printf "  %-4s %-6s \"%s\" (desativado)\n", eid[i], kind[i], lab[i]
      continue
    }
    if (grp[i] != "" && gdone[grp[i]] != i && !ALL) { hidden++; continue }
    extra = ""
    if (kind[i] == "input") extra = (fl[i] ~ /password/ ? " (senha, digitar)" : " (digitar)")
    if (fl[i] ~ /checked/) extra = extra " [ligado]"
    if (fl[i] ~ /selected/) extra = extra " [selecionado]"
    if (grp[i] != "" && !ALL) extra = extra " (1 de " gsize[grp[i]] " itens parecidos)"
    d = (key[i] in dest) ? " → " dest[key[i]] : " ?"
    if (kind[i] == "input") d = (key[i] in dest) ? " → " dest[key[i]] : ""
    printf "  %-4s %-6s \"%s\"%s%s\n", eid[i], kind[i], lab[i], extra, d
    shown++
  }
  if (hidden) printf "  (+%d itens parecidos ocultos; observe --all mostra todos)\n", hidden
  if (sc != "") print "ROLAGEM:" sc
  if (tx != "") print "TEXTO (não clicável): " tx (ntx > 14 && !ALL ? " | … (+" (ntx - 14) ")" : "")
}
