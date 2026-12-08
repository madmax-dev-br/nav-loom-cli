# screens/<id>.md from the last capture of the screen (stdin).
# vars: SID NAME APP PLATFORM VISITS SHOT EDGES NOTES (notes file: "purpose<TAB>text" and "key<TAB>note")
function yq(s) { gsub(/\\/, "\\\\", s); gsub(/"/, "\\\"", s); return "\"" s "\"" }
function cell(s) { gsub(/\|/, "\\|", s); return s }
BEGIN {
  FS = "\t"
  while ((getline line < EDGES) > 0) {
    split(line, e, "\t")
    if (e[1] == SID) { nx++; xa[nx] = e[2]; xk[nx] = e[3]; xl[nx] = e[4]; xt[nx] = e[5]; xc[nx] = e[6]; dest[e[3]] = e[5] }
    if (e[5] == SID && e[1] != SID) { ni++; ia[ni] = e[2]; ifr[ni] = e[1]; il[ni] = e[4] }
  }
  close(EDGES)
  while ((getline line < NOTES) > 0) { split(line, p, "\t"); if (p[1] == "purpose") purpose = p[2]; else note[p[1]] = p[2] }
  close(NOTES)
}
$1 == "I" { info[$2] = $3; next }
$1 == "E" { n++; for (k = 2; k <= 17; k++) F[n, k] = $k }
END {
  for (i = 1; i <= n; i++) {
    if (F[i, 3] == "scroll") ns++
    else if (F[i, 4] != "") { nc++; if (!(F[i, 5] in dest) && F[i, 3] != "input") { if (F[i, 14] == "" || !(F[i, 14] in gq)) { un = un (un == "" ? "" : ", ") yq(F[i, 6]); nu++ } ; if (F[i, 14] != "") gq[F[i, 14]] = 1 } }
    else nt++
  }
  print "---"
  print "screen: " SID; print "name: " yq(NAME); print "kind: " info["kind"]; print "platform: " PLATFORM; print "app: " APP
  print "activity: " yq(info["activity"]); print "header: " yq(info["header"]); print "visits: " VISITS
  print "screenshot: " (SHOT != "" ? SHOT : "null"); print "purpose: " yq(purpose)
  printf "counts: {\"clicaveis\": %d, \"rolagens\": %d, \"textos\": %d, \"nao_explorados\": %d}\n", nc, ns, nt, nu
  print "exits:"; if (!nx) print "  []"
  for (j = 1; j <= nx; j++) printf "  - {\"action\": %s, \"via\": %s, \"key\": %s, \"to\": %s, \"count\": %d}\n", js(xa[j]), js(xl[j]), js(xk[j]), js(xt[j]), xc[j]
  print "entries:"; if (!ni) print "  []"
  for (j = 1; j <= ni; j++) printf "  - {\"from\": %s, \"action\": %s, \"via\": %s}\n", js(ifr[j]), js(ia[j]), js(il[j])
  print "unexplored: [" un "]"
  print "---"
  print "# " NAME; print ""
  if (purpose != "") { print "**Propósito:** " purpose; print "" }
  if (SHOT != "") { print "![" NAME "](" SHOT ")"; print "" }
  print "## Clicáveis"; print ""; print "| tipo | rótulo | id | ação | leva a | nota |"; print "|---|---|---|---|---|---|"
  for (i = 1; i <= n; i++) if (F[i, 4] != "" && F[i, 3] != "scroll")
    printf "| %s | %s | %s | %s | %s | %s |\n", F[i, 3], cell(F[i, 6]), (F[i, 7] != "" ? "`" F[i, 7] "`" : ""), F[i, 4], ((F[i, 5] in dest) ? "[" dest[F[i, 5]] "](" dest[F[i, 5]] ".md)" : "?"), cell(note[F[i, 5]])
  print ""
  if (ns) { print "## Rolagem"; print ""; for (i = 1; i <= n; i++) if (F[i, 3] == "scroll") print "- " F[i, 6] (F[i, 7] != "" ? " (`" F[i, 7] "`)" : ""); print "" }
  if (nt) { print "## Texto visível (não clicável)"; print ""; for (i = 1; i <= n; i++) if (F[i, 4] == "" && F[i, 3] != "scroll") print "- " F[i, 6]; print "" }
  if (ni) { print "## Como chegar"; print ""; for (j = 1; j <= ni; j++) print "- de [" ifr[j] "](" ifr[j] ".md): " ia[j] " \"" il[j] "\""; print ""; print "Atalho: `navloom goto " SID "`"; print "" }
}
