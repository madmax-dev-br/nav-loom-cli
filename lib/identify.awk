# Which known screen is this? vars: SCR (screen file), DIR (map folder)
# Prints "KNOWN<TAB>id<TAB>score" or "NEW<TAB>id<TAB>name<TAB>kind"
# Index DIR/screens.tsv: id kind activity header name visits first last
# Signatures DIR/screens/<id>.sig: one token per line (tokens "a:..." are ignored)

function jacc(id,   f, a, s, best) {
  best = jacc1(DIR "/screens/" id ".sig")
  a = DIR "/screens/" id ".alts"   # other looks of the same screen (scrolled further down), one file name per line
  while ((getline f < a) > 0) if (f != "") { s = jacc1(DIR "/screens/" f); if (s > best) best = s }
  close(a)
  return best
}
function jacc1(f,   line, inter, n, uni) {
  inter = 0; n = 0
  delete other
  while ((getline line < f) > 0) { if (line == "" || line ~ /^a:/) continue; other[line] = 1; n++; if (line in cur) inter++ }
  close(f)
  uni = ncur + n - inter
  return uni ? inter / uni : 1
}

BEGIN {
  FS = "\t"; ncur = 0
  while ((getline line < SCR) > 0) {
    split(line, p, "\t")
    if (p[1] == "I") info[p[2]] = p[3]
    else if (p[1] == "S" && p[2] !~ /^a:/) { if (!(p[2] in cur)) ncur++; cur[p[2]] = 1 }
    else if (p[1] == "E" && p[3] == "text" && first == "" && length(p[6]) >= 2 && length(p[6]) <= 50) first = p[6]
  }
  close(SCR)
  header = info["header"]; act = info["activity"]; kind = info["kind"]
  best = ""; bestscore = 0
  idx = DIR "/screens.tsv"
  while ((getline line < idx) > 0) {
    split(line, s, "\t"); id = s[1]
    if (id == "" || id ~ /^#/) continue
    used[id] = 1
    if (id == PREV) pkind = s[2]
    if (s[2] != kind) continue
    if (act != "" && s[3] != "" && s[3] != act) continue
    score = jacc(id)
    same = header != "" && norm(header) == norm(s[4])
    thr = same ? 0.40 : ((header == "" || s[4] == "") ? 0.60 : 0.85)
    if (score >= thr && score + (same ? 0.2 : 0) > bestscore) { best = id; bestscore = score + (same ? 0.2 : 0) }
  }
  close(idx)
  # a scroll keeps the screen: content that moved in is the same screen further down (PREV = screen scrolled)
  if (PREV != "" && best != PREV && pkind == kind) {
    ps = jacc(PREV)
    if (best == "" || ps >= 0.10) { printf "KNOWN\t%s\t%.2f\tscrolled\n", PREV, ps; exit }
  }
  if (best != "") { printf "KNOWN\t%s\t%.2f\n", best, (bestscore > 1 ? 1 : bestscore); exit }
  base = header
  if (base == "") { base = act; sub(/.*\./, "", base) }
  if (base == "") base = "tela"
  name = header != "" ? header : base
  if (kind == "external") { base = "externo-" (first != "" ? first : (info["foreground"] != "" ? info["foreground"] : "app")); name = base }
  else if (kind == "dialog") base = "dialogo-" base
  sl = slug(base, "tela"); id = sl; k = 2
  while (id in used) id = sl "-" k++
  printf "NEW\t%s\t%s\t%s\n", id, name, kind
}
