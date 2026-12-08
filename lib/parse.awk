# One capture (meta lines + uiautomator XML) -> screen file:
#   I <name> <value>        info (package, activity, keyboard, times, header, dialog ...)
#   E <17 columns>          one element per line, in reading order (see COLS below)
#   S <token>               signature token used to recognize the screen
# vars: W H (screen size in pixels), APP (package under test)
#
# Element columns: E eid kind act key label rid x1 y1 x2 y2 path tree group flags inscroll hint
# kind: button input toggle tab item scroll text image   act: tap type toggle scroll or empty

function attr(r, name,   p, s, q) {
  p = index(r, " " name "=\""); if (!p) return ""
  s = substr(r, p + length(name) + 3); q = index(s, "\"")
  return substr(s, 1, q - 1)
}
function unent(s) {
  gsub(/&lt;/, "<", s); gsub(/&gt;/, ">", s); gsub(/&quot;/, "\"", s); gsub(/&apos;/, "'", s)
  gsub(/&#10;|&#13;|&#9;/, " ", s); gsub(/&#x?[0-9a-fA-F]+;/, " ", s); gsub(/&amp;/, "\\&", s)
  gsub(/[\t\r\n]+/, " ", s)
  return trim(s)
}
function shortcls(c,   n, p) { n = split(c, p, "."); c = p[n]; sub(/^XCUIElementType/, "", c); return c }
function shortrid(r,   p) { p = index(r, ":id/"); return p ? substr(r, p + 4) : r }

# texts of the descendants of node i, unique, preorder, at most lim
function under(i, lim,   st, sp, c, k, t, out, n, seen) {
  sp = 0; n = 0; out = ""
  for (k = nch[i]; k >= 1; k--) st[++sp] = ch[i, k]
  while (sp > 0 && n < lim) {
    c = st[sp--]
    t = TX[c] != "" ? TX[c] : DS[c]
    if (t != "" && !((t) in seen)) { seen[t] = 1; out = out (n ? " · " : "") t; n++ }
    for (k = nch[c]; k >= 1; k--) st[++sp] = ch[c, k]
  }
  UNDERN = n
  return out
}

{ lines[++NL] = $0 }

END {
  xml = ""; inxml = 0
  for (i = 1; i <= NL; i++) {
    l = lines[i]; sub(/\r$/, "", l)
    if (inxml) { xml = xml " " l; continue }
    if (l ~ /^@@XML/) { inxml = 1; continue }
    if (l ~ /^@@T0 /) T0 = substr(l, 6)
    else if (l ~ /^@@T1 /) T1 = substr(l, 6)
    else if (l ~ /^@@ACT /) {
      if (match(l, /[A-Za-z0-9_.]+\/[A-Za-z0-9_.$]+/)) {
        comp = substr(l, RSTART, RLENGTH); PKG = substr(comp, 1, index(comp, "/") - 1); ACT = substr(comp, index(comp, "/") + 1)
        if (index(ACT, PKG ".") == 1) ACT = substr(ACT, length(PKG) + 1)
      }
    } else if (l ~ /^@@FOCUS /) {
      f = l; sub(/.*mCurrentFocus=Window\{[^ ]* [^ ]* /, "", f); sub(/\}.*$/, "", f)
      if (f ~ /mCurrentFocus/) f = ""
      FOCUS = trim(f)
    } else if (l ~ /^@@IME / && l ~ /mInputShown=true/) KBD = 1
  }
  if (index(xml, "<hierarchy") == 0 || index(xml, "</hierarchy>") == 0) { print "I\terror\tsem hierarquia (uiautomator não devolveu XML)"; exit 2 }

  nrec = split(xml, R, "<")
  d = 0; N = 0; cnt[0] = 0
  for (r = 1; r <= nrec; r++) {
    rec = R[r]
    if (rec ~ /^\/node/) { d--; continue }
    if (rec !~ /^node /) continue
    t = rec; sub(/[ \t\r\n]+$/, "", t)
    selfclose = (t ~ /\/>$/)
    n = ++N
    idx = cnt[d]++
    PATH[n] = d == 0 ? idx : PATH[stk[d - 1]] "/" idx
    PAR[n] = d == 0 ? 0 : stk[d - 1]
    if (PAR[n]) ch[PAR[n], ++nch[PAR[n]]] = n
    if (attr(rec, "class") ~ /^XCUIElementType/) IOS = 1
    CL[n] = shortcls(attr(rec, "class")); TX[n] = unent(attr(rec, "text")); DS[n] = unent(attr(rec, "content-desc"))
    RI[n] = shortrid(attr(rec, "resource-id")); HI[n] = unent(attr(rec, "hint")); PK[n] = attr(rec, "package")
    b = attr(rec, "bounds"); gsub(/[^0-9-]+/, " ", b); split(trim(b), bb, " ")
    X1[n] = bb[1] + 0; Y1[n] = bb[2] + 0; X2[n] = bb[3] + 0; Y2[n] = bb[4] + 0
    CK[n] = attr(rec, "clickable") == "true" || attr(rec, "long-clickable") == "true"
    CH[n] = attr(rec, "checkable") == "true"; CD[n] = attr(rec, "checked") == "true"; SE[n] = attr(rec, "selected") == "true"
    ED[n] = (CL[n] ~ /EditText|AutoCompleteTextView/) || (attr(rec, "class") ~ /^XCUIElementType(TextField|SecureTextField|SearchField|TextView)$/)
    SC[n] = attr(rec, "scrollable") == "true"; EN[n] = attr(rec, "enabled") != "false"
    PW[n] = attr(rec, "password") == "true"; FO[n] = attr(rec, "focused") == "true"
    if (CL[n] ~ /ProgressBar/) PROG = 1
    if (PK[n] != "") PKGS[PK[n]] = 1
    SA[n] = d == 0 ? 0 : (SC[stk[d - 1]] ? stk[d - 1] : SA[stk[d - 1]])
    AA[n] = d == 0 ? 0 : ((CK[stk[d - 1]] || CH[stk[d - 1]] || ED[stk[d - 1]]) ? stk[d - 1] : AA[stk[d - 1]])
    if (!selfclose) { stk[d] = n; d++; cnt[d] = 0 }
  }

  E = 0
  for (n = 1; n <= N; n++) {
    if (X2[n] - X1[n] <= 1 || Y2[n] - Y1[n] <= 1) continue
    if (IOS && CL[n] ~ /^(Application|Window)$/) continue   # the app name, not part of the screen
    if (W && (X1[n] >= W || X2[n] <= 0)) continue
    if (H && (Y1[n] >= H || Y2[n] <= 0)) continue
    inter = CK[n] || CH[n] || ED[n]
    own = TX[n] != "" ? TX[n] : DS[n]
    kind = ""; act = ""
    if (ED[n]) { kind = "input"; act = "type" }
    else if (CH[n] || CL[n] ~ /^(Switch|CheckBox|RadioButton|ToggleButton|SwitchCompat)$/) {
      if (!inter && !CH[n]) continue
      kind = "toggle"; act = "toggle"
    } else if (inter) {
      kind = "button"; act = "tap"
      if (CL[n] ~ /Tab/ || (PAR[n] && CL[PAR[n]] ~ /Tab/)) kind = "tab"
      else if (SA[n]) kind = "item"
    } else if (SC[n]) { kind = "scroll"; act = "scroll" }
    else if (own != "" && !AA[n]) { kind = CL[n] ~ /Image/ ? "image" : "text" }
    else continue
    label = own
    if (label == "" && kind != "scroll") label = under(n, 3)
    if (kind == "input" && label == "") label = HI[n] != "" ? HI[n] : (RI[n] != "" ? RI[n] : "campo")
    if (label == "" && kind == "scroll") label = "lista " ((Y2[n] - Y1[n]) >= (X2[n] - X1[n]) ? "vertical" : "horizontal")
    if (label == "" && RI[n] != "" && kind ~ /^(button|item|tab|toggle)$/) label = "[" RI[n] "]"
    if (label == "" && kind ~ /^(button|item|tab)$/) label = "(sem rótulo " CL[n] ")"
    fl = ""
    if (PW[n]) fl = fl ",password"
    if (CD[n]) fl = fl ",checked"
    if (SE[n]) fl = fl ",selected"
    if (!EN[n]) { fl = fl ",disabled"; if (act != "") act = "" }
    if (FO[n] && kind == "input") fl = fl ",focused"
    sub(/^,/, "", fl)
    tree = CL[n]; a = PAR[n]
    for (k = 1; k < 4 && a; k++) { tree = CL[a] "/" tree; a = PAR[a] }
    under(n, 6)
    E++
    en[E] = n; ek[E] = kind; ea[E] = act; el[E] = ucut(label, 120); efl[E] = fl
    etree[E] = tree; eshape[E] = CL[n] "|" RI[n] "|" UNDERN
  }

  # reading order: rows of 8 px, then left to right (insertion sort over indexes)
  for (i = 1; i <= E; i++) ord[i] = i
  for (i = 2; i <= E; i++) {
    v = ord[i]; kv = int(Y1[en[v]] / 8) * 100000 + X1[en[v]]; j = i - 1
    while (j >= 1 && int(Y1[en[ord[j]]] / 8) * 100000 + X1[en[ord[j]]] > kv) { ord[j + 1] = ord[j]; j-- }
    ord[j + 1] = v
  }

  # bottom tab bar: 3-6 tappable elements on one row near the bottom, spanning the width (a custom bar has no Tab class)
  if (H && W) {
    for (i = 1; i <= E; i++) if (ea[i] == "tap" && Y1[en[i]] > H * 0.8) { rk = int(Y1[en[i]] / 8); rowc[rk]++; roww[rk] += X2[en[i]] - X1[en[i]] }
    for (i = 1; i <= E; i++) if (ea[i] == "tap" && Y1[en[i]] > H * 0.8) { rk = int(Y1[en[i]] / 8); if (rowc[rk] >= 3 && rowc[rk] <= 6 && roww[rk] >= W * 0.85) { ek[i] = "tab"; istab[i] = 1 } }
  }

  # look-alike rows of one scrollable list: a group (only one of them needs exploring)
  for (i = 1; i <= E; i++) if (!istab[i] && (ea[i] == "tap" || ea[i] == "toggle") && SA[en[i]]) gcount[SA[en[i]] SUBSEP eshape[i]]++
  for (i = 1; i <= E; i++) {
    eg[i] = ""
    if (!istab[i] && (ea[i] == "tap" || ea[i] == "toggle") && SA[en[i]] && gcount[SA[en[i]] SUBSEP eshape[i]] >= 3) eg[i] = "g:" hash8(eshape[i])
  }

  # header
  top = H ? H * 0.24 : 500
  dialog = (FOCUS != "" && FOCUS !~ /\// && FOCUS != "null")
  rn = 1
  if (N && H && W && (Y2[rn] - Y1[rn]) < H * 0.85 && (X2[rn] - X1[rn]) < W * 0.98) dialog = 1
  header = ""
  if (dialog) for (o = 1; o <= E && header == ""; o++) { i = ord[o]; t = el[i]; if (ek[i] == "text" && length(t) >= 2 && length(t) <= 60) header = t }
  for (o = 1; o <= E && header == ""; o++) {
    i = ord[o]; n = en[i]; t = el[i]
    if (ek[i] == "text" && Y1[n] < top && !SA[n] && length(t) >= 2 && length(t) <= 48 && t !~ /^[0-9: %.,\/]+$/ && RI[n] ~ /[Tt]itle|toolbar|header|titulo/) header = t
  }
  for (o = 1; o <= E && header == ""; o++) {
    i = ord[o]; n = en[i]; t = el[i]
    if (ek[i] == "text" && Y1[n] < top && !SA[n] && length(t) >= 2 && length(t) <= 48 && t !~ /^[0-9: %.,\/]+$/) header = t
  }
  # iOS (SwiftUI): the whole screen is often one ScrollView, so its title sits inside it
  if (IOS) for (o = 1; o <= E && header == ""; o++) {
    i = ord[o]; n = en[i]; t = el[i]
    if (ek[i] == "text" && Y1[n] < top && Y1[SA[n]] < top && length(t) >= 2 && length(t) <= 48 && t !~ /^[0-9: %.,\/]+$/) header = t
  }

  fg = FOCUS; if (index(fg, "/")) fg = substr(fg, 1, index(fg, "/") - 1); else fg = ""
  if (fg == "") fg = PKG
  pk = ""; for (p in PKGS) pk = pk (pk == "" ? "" : ",") p
  ext = 0
  if (APP != "" && ((fg != "" && fg != APP) || (pk != "" && !(APP in PKGS)))) ext = 1
  tread = ""   # when the tree was read: uiautomator reads the screen about 0.9 s before it returns
  if (T1 != "") { tread = T1 - 0.9; if (T0 != "" && tread < T0 + 0) tread = T0 + 0; tread = sprintf("%.3f", tread) }

  print "I\tpkg\t" PKG; print "I\tactivity\t" ACT; print "I\tfocus\t" FOCUS; print "I\tforeground\t" fg
  print "I\tpackages\t" pk; print "I\tkbd\t" (KBD ? 1 : 0); print "I\tw\t" W; print "I\th\t" H
  print "I\tt0\t" T0; print "I\tt1\t" T1; print "I\tt\t" tread
  print "I\troot\t" X1[rn] " " Y1[rn] " " X2[rn] " " Y2[rn]
  print "I\tkind\t" (ext ? "external" : (dialog ? "dialog" : "screen"))
  print "I\theader\t" header; print "I\tprogress\t" (PROG ? 1 : 0)

  for (o = 1; o <= E; o++) {
    i = ord[o]; n = en[i]
    if (RI[n] != "") { base = "r:" RI[n]; if (ea[i] == "") base = base ":" ucut(norm(el[i]), 30) }
    else if (ek[i] == "input" && HI[n] != "") base = "input:" ucut(norm(HI[n]), 60)
    else if (el[i] != "" && el[i] !~ /^\(sem rótulo/ && ek[i] != "input") base = ek[i] ":" ucut(norm(el[i]), 60)
    else base = ek[i] "@" int(10 * int((X1[n] + X2[n]) / 2) / (W ? W : 1)) "," int(20 * int((Y1[n] + Y2[n]) / 2) / (H ? H : 1))
    c = ++seenkey[base]
    key = c == 1 ? base : base "#" c
    printf "E\te%d\t%s\t%s\t%s\t%s\t%s\t%d\t%d\t%d\t%d\t%s\t%s\t%s\t%s\t%d\t%s\n", o, ek[i], ea[i], key, el[i], RI[n], X1[n], Y1[n], X2[n], Y2[n], PATH[n], etree[i], eg[i], efl[i], SA[n] ? 1 : 0, HI[n]
    # signature
    if (ek[i] == "scroll") { sig["s:" (RI[n] != "" ? RI[n] : CL[n])] = 1; continue }
    if (eg[i] != "") { sig["g:" eshape[i]] = 1; continue }
    if (RI[n] != "") sig["r:" RI[n]] = 1
    # content of a list changes; but tabs stay, and when the whole screen is one scroll (SwiftUI, Compose) its top is the screen
    if (SA[n] && !istab[i] && !(H && Y2[SA[n]] - Y1[SA[n]] >= H * 0.85 && Y1[n] < H * 0.24)) continue
    lab = norm(el[i])
    if (ea[i] != "" && length(lab) <= 32) sig["b:" lab] = 1
    else if (ek[i] == "text" && length(lab) <= 40) sig["t:" lab] = 1
  }
  for (s in sig) print "S\t" s
}
