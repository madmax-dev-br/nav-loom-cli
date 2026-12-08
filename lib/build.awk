# User recording, done after the fact: touches (gestures.tsv) + timed screen captures (caps.tsv) -> steps.
# vars: CAPS GEST EDGES DIR PRIOR W H START SETTLE   (PRIOR: screens as the map knew them before the session)
#   CAPS: t_read t0 t1 screen_file screen kbd kbtop   (sorted by t_read, all on the device clock)
# Output: STEP<TAB>json | EDGE<TAB>from action key label to | LOG<TAB>text
#
# The screen a person touched is the last capture read before the finger went down. Where a gesture led is
# the last capture read after it ended (plus SETTLE) and before the next touch. Without such a capture the
# destination comes from the map (to_by "mapa") or from the first later capture (uncertain).

function load(f,   line, p, n) {
  if (f in loaded) return
  loaded[f] = 1; n = 0
  while ((getline line < f) > 0) {
    if (substr(line, 1, 2) != "E\t") continue
    split(line, p, "\t"); n++
    Ek[f, n] = p[3]; Ea[f, n] = p[4]; Ey[f, n] = p[5]; El[f, n] = p[6]; Er[f, n] = p[7]
    X1[f, n] = p[8]; Y1[f, n] = p[9]; X2[f, n] = p[10]; Y2[f, n] = p[11]; Ep[f, n] = p[12]; Et[f, n] = p[13]
    Eg[f, n] = p[14]; Ef[f, n] = p[15]; Eh[f, n] = p[17]
  }
  close(f); NE[f] = n
}
function pathgt(a, b,   pa, pb, na, nb, i) {
  na = split(a, pa, "/"); nb = split(b, pb, "/")
  for (i = 1; i <= na && i <= nb; i++) if (pa[i] + 0 != pb[i] + 0) return pa[i] + 0 > pb[i] + 0
  return na > nb
}
function ins(f, i, x, y, r) { return X1[f, i] - r <= x && x <= X2[f, i] + r && Y1[f, i] - r <= y && y <= Y2[f, i] + r }
function area(f, i) { return (X2[f, i] - X1[f, i]) * (Y2[f, i] - Y1[f, i]) }
# the actionable component under the finger, drawn on top (later and deeper in the tree)
function at(f, x, y, reach,   i, best, bd, dx, dy) {
  if (f == "") return 0
  load(f); best = 0
  for (i = 1; i <= NE[f]; i++) if (Ek[f, i] != "scroll" && Ea[f, i] != "" && ins(f, i, x, y, 0)) if (!best || pathgt(Ep[f, i], Ep[f, best])) best = i
  if (!best && reach > 0) {
    bd = -1
    for (i = 1; i <= NE[f]; i++) if (Ek[f, i] != "scroll" && Ea[f, i] != "" && ins(f, i, x, y, reach)) {
      dx = X1[f, i] - x; if (x - X2[f, i] > dx) dx = x - X2[f, i]; if (dx < 0) dx = 0
      dy = Y1[f, i] - y; if (y - Y2[f, i] > dy) dy = y - Y2[f, i]; if (dy < 0) dy = 0
      if (bd < 0 || dx * dx + dy * dy < bd) { bd = dx * dx + dy * dy; best = i }
    }
  }
  return best
}
function scrollat(f, x, y,   i, best) {
  if (f == "") return 0
  load(f); best = 0
  for (i = 1; i <= NE[f]; i++) if (Ek[f, i] == "scroll" && ins(f, i, x, y, 0)) if (!best || area(f, i) < area(f, best)) best = i
  return best
}
function bykey(f, k,   i) { if (f == "") return 0; load(f); for (i = 1; i <= NE[f]; i++) if (Ey[f, i] == k) return i; return 0 }
function tj(f, i,   s) {
  s = "{\"key\": " js(Ey[f, i])
  if (Er[f, i] != "") s = s ", \"rid\": " js(Er[f, i])
  if (El[f, i] != "") s = s ", \"label\": " js(ucut(El[f, i], 80))
  s = s ", \"kind\": " js(Ek[f, i]) ", \"path\": " js(Ep[f, i]) ", \"tree\": " js(Et[f, i])
  if (Eg[f, i] != "") s = s ", \"group\": " js(Eg[f, i])
  return s "}"
}
function fp(x, y) { return "[" round3(x / W) ", " round3(y / H) "]" }

# A dump reads the screen at an unknown moment between its start (plus the time uiautomator takes to start)
# and its end (minus the time it takes to write out); under load that window grows to several seconds.
# A capture only counts as evidence for a period when its whole window falls inside the period.
function latest(a, b,   c, r) { r = 0; for (c = 1; c <= NC; c++) if (clo[c] >= a && chi[c] < b && (!r || chi[c] > chi[r])) r = c; return r }
function after(a,   c, r) { r = 0; for (c = 1; c <= NC; c++) if (clo[c] >= a && (!r || clo[c] < clo[r])) r = c; return r }
function setcur(c) { cur_c = c; cur_f = cf[c]; cur_s = cs[c]; cur_kbd = ck[c]; cur_kbtop = ckt[c]; stale = 0 }
# elements of screen s when no capture shows the moment of a touch: the first capture of s read after it
# (same screen, so the same layout), else the last capture the map kept for s
function capof(s, a,   c) { for (c = 1; c <= NC; c++) if (clo[c] >= a && cs[c] == s) return cf[c]; return "" }
function screenfile(s,   f, line) {
  f = PRIOR "/" s ".scr"; if (PRIOR != "" && (getline line < f) > 0) { close(f); return f } ; close(f)
  f = DIR "/screens/" s ".scr"; if ((getline line < f) > 0) { close(f); return f } ; close(f); return "" }

function emit(json) { print "STEP\t" json; fflush() }
function begin(action, via, key, extra, t1, unsure) {
  pend = 1; p_action = action; p_via = via; p_key = key; p_extra = extra; p_t1 = t1; p_from = cur_s; p_uns = unsure
  p_inkey = ""; p_dir = ""
  if (match(extra, /"dir": "[a-z]+"/)) p_dir = substr(extra, RSTART + 8, RLENGTH - 9)
}
function finish(limit,   c, to, by, uns, s, lab) {
  if (!pend) return
  pend = 0; uns = p_uns; by = ""
  c = latest(p_t1 + SETTLE, limit)
  if (c) {
    to = cs[c]; setcur(c)
    if (p_action ~ /^(tap|longpress|doubletap|back)$/) { print "EDGE\t" p_from "\t" (p_action == "doubletap" ? "tap" : p_action) "\t" p_key "\t" p_via "\t" to; known[p_from, p_action, p_key] = to }
    for (k in moved) if (index(k, to SUBSEP) == 1) delete moved[k]
  } else {
    to = known[p_from, p_action, p_key]
    if (to != "" && p_action != "scroll" && p_action != "drag") by = "mapa"
    else if (p_action == "scroll" || p_action == "drag") { to = p_from; by = "mapa" }
    else { c = after(p_t1 + SETTLE); uns = 1; to = c ? cs[c] : p_from }
    if (to != cur_s) { cur_s = to; cur_f = screenfile(to); stale = 1 }
    if (p_inkey != "") moved[p_from SUBSEP p_inkey] = 1
  }
  n++
  s = "{\"n\": " n ", \"from\": " js(p_from) ", \"action\": " js(p_action)
  if (p_via != "") s = s ", \"via\": " js(p_via)
  if (p_key != "") s = s ", \"key\": " js(p_key)
  s = s ", \"to\": " js(to)
  if (by != "") s = s ", \"to_by\": " js(by)
  if (uns) s = s ", \"uncertain\": true"
  emit(s p_extra "}")
  print "LOG\t[" n "] " p_from " " p_action " " (p_via != "" ? p_via : p_dir) " -> " to (by != "" ? " (pelo mapa)" : "") (uns ? " (incerto)" : "")
}
# between gestures: follow what the screen did by itself (loading, redirects)
function refresh(limit,   c, frm) {
  c = latest(last_t1 + SETTLE, limit)
  if (!c || c == cur_c) return
  frm = cur_s; setcur(c)
  if (frm != "" && cs[c] != frm && !ty_on) {
    n++; emit("{\"n\": " n ", \"from\": " js(frm) ", \"action\": \"auto\", \"to\": " js(cs[c]) "}")
    print "LOG\t[" n "] " frm " mudou sozinha -> " cs[c]
  }
}
function flush_typing(limit,   c, f, i, txt, s, pw, fname) {
  if (!ty_on) return
  ty_on = 0
  if (!ty_count) return
  c = latest(ty_last + SETTLE, limit); if (!c) c = after(ty_last + SETTLE)
  f = c ? cf[c] : ""; i = bykey(f, ty_key)
  pw = ty_pw || (i && Ef[f, i] ~ /password/)
  fname = ty_field
  n++
  s = "{\"n\": " n ", \"from\": " js(ty_scr) ", \"action\": \"type\", \"key\": " js(ty_key) ", \"field\": " js(fname)
  if (pw) { sv = slug(fname, "senha"); gsub(/-/, "_", sv); s = s ", \"secret\": " js(sv) }
  else if (i) { txt = El[f, i]; if (txt == fname || txt == Eh[f, i]) txt = ""; s = s ", \"text\": " js(txt) }
  if (c) setcur(c)
  emit(s ", \"to\": " js(cur_s) "}")
  print "LOG\t[" n "] digitou em " fname
  last_t1 = ty_last
}

BEGIN {
  FS = "\t"
  if (LAG0 == "") LAG0 = 0.8   # uiautomator start-up before it can read the screen
  if (LAG1 == "") LAG1 = 0.3   # writing the file after reading it
  while ((getline line < CAPS) > 0) { split(line, p, "\t"); NC++; ct[NC] = p[1] + 0; clo[NC] = p[2] + LAG0; chi[NC] = p[3] - LAG1; if (p[2] == "" || p[3] == "") { clo[NC] = ct[NC]; chi[NC] = ct[NC] }
    if (clo[NC] > chi[NC]) clo[NC] = chi[NC]; cf[NC] = p[4]; cs[NC] = p[5]; ck[NC] = p[6] + 0; ckt[NC] = p[7] + 0 }
  close(CAPS)
  while ((getline line < EDGES) > 0) { split(line, p, "\t"); if (p[6] + 0 >= cnt[p[1], p[2], p[3]]) { known[p[1], p[2], p[3]] = p[5]; cnt[p[1], p[2], p[3]] = p[6] + 0 } }
  close(EDGES)
  while ((getline line < GEST) > 0) {
    split(line, p, "\t")
    if (p[1] == "G" && p[2] + 0 < START) continue
    if (p[1] == "K" && p[2] + 0 < START) continue
    NG++; gk[NG] = p[1]
    if (p[1] == "K") { g0[NG] = p[2] + 0; g1[NG] = g0[NG]; gkey[NG] = p[3] }
    else { g0[NG] = p[2] + 0; g1[NG] = p[3] + 0; gx0[NG] = p[4]; gy0[NG] = p[5]; gx1[NG] = p[6]; gy1[NG] = p[7]; gm[NG] = p[8]; fx0[NG] = p[9]; fy0[NG] = p[10]; fx1[NG] = p[11]; fy1[NG] = p[12] }
  }
  close(GEST)
  for (i = 2; i <= NG; i++) {   # by start time (keys are written when released, touches when lifted)
    j = i
    while (j > 1 && g0[j - 1] > g0[j]) {
      split(gk[j] SUBSEP g0[j] SUBSEP g1[j] SUBSEP gkey[j] SUBSEP gx0[j] SUBSEP gy0[j] SUBSEP gx1[j] SUBSEP gy1[j] SUBSEP gm[j] SUBSEP fx0[j] SUBSEP fy0[j] SUBSEP fx1[j] SUBSEP fy1[j], a, SUBSEP)
      gk[j] = gk[j-1]; g0[j] = g0[j-1]; g1[j] = g1[j-1]; gkey[j] = gkey[j-1]; gx0[j] = gx0[j-1]; gy0[j] = gy0[j-1]; gx1[j] = gx1[j-1]; gy1[j] = gy1[j-1]; gm[j] = gm[j-1]; fx0[j] = fx0[j-1]; fy0[j] = fy0[j-1]; fx1[j] = fx1[j-1]; fy1[j] = fy1[j-1]
      gk[j-1] = a[1]; g0[j-1] = a[2] + 0; g1[j-1] = a[3] + 0; gkey[j-1] = a[4]; gx0[j-1] = a[5]; gy0[j-1] = a[6]; gx1[j-1] = a[7]; gy1[j-1] = a[8]; gm[j-1] = a[9]; fx0[j-1] = a[10]; fy0[j-1] = a[11]; fx1[j-1] = a[12]; fy1[j-1] = a[13]
      j--
    }
  }

  first = NG ? g0[1] : 1e18
  c = latest(START, first); if (!c) c = after(START)
  if (!c) { print "LOG\tnenhuma captura de tela"; exit 1 }
  setcur(c); n = 1
  emit("{\"n\": 1, \"action\": \"launch\", \"to\": " js(cur_s) "}")
  print "LOG\t[1] abriu o app -> " cur_s
  last_t1 = START

  for (i = 1; i <= NG; i++) {
    t0 = g0[i]
    print "LOG\tgesto " gk[i] " " sprintf("%.3f %.3f", t0, g1[i]) (gk[i] == "G" ? " (" gx0[i] "," gy0[i] ")->(" gx1[i] "," gy1[i] ")" (gm[i] ? " 2 dedos" : "") : " " gkey[i])
    if (pend) finish(t0); else if (!ty_on) refresh(t0)
    late = stale
    if (stale) { f2 = screenfile(cur_s); if (f2 == "") f2 = capof(cur_s, t0); if (f2 != "") cur_f = f2 }
    if (gk[i] == "K") {
      flush_typing(t0)
      a = gkey[i] == "KEY_BACK" ? "back" : (gkey[i] == "KEY_HOMEPAGE" ? "home" : "system")
      begin(a, "", "", "", g1[i], late); last_t1 = g1[i]; continue
    }
    if (gm[i]) {
      flush_typing(t0)
      ex = ", \"zoom\": \"?\""
      if (fx0[i] != "" && fy0[i] != "" && fx1[i] != "" && fy1[i] != "") {
        d0 = sqrt((gx0[i] - fx0[i]) ^ 2 + (gy0[i] - fy0[i]) ^ 2); d1 = sqrt((gx1[i] - fx1[i]) ^ 2 + (gy1[i] - fy1[i]) ^ 2)
        ex = ", \"zoom\": " js(d1 > d0 ? "afastar (ampliar)" : "aproximar (reduzir)") ", \"center\": " fp((gx0[i] + fx0[i]) / 2, (gy0[i] + fy0[i]) / 2) (d0 ? ", \"scale\": " int(d1 / d0 * 100 + 0.5) / 100 : "")
      }
      begin("pinch", "", "", ex, g1[i], late); last_t1 = g1[i]; continue
    }
    dx = gx1[i] - gx0[i]; dy = gy1[i] - gy0[i]; dist = sqrt(dx * dx + dy * dy); dur = g1[i] - g0[i]
    if (dist < 0.035 * W) {
      x = gx0[i]; y = gy0[i]
      if (cur_kbd || ty_on) {
        kt = (cur_kbd && cur_kbtop > 0) ? cur_kbtop : 0.58 * H
        if (y >= kt) { if (ty_on) { ty_last = g1[i]; ty_count++ } ; continue }
      }
      flush_typing(t0)
      kind = dur >= 0.6 ? "longpress" : "tap"
      if (kind == "tap" && i < NG && gk[i + 1] == "G" && !gm[i + 1] && g0[i + 1] - g1[i] < 0.35 && abs(gx0[i + 1] - x) < 0.05 * W && abs(gy0[i + 1] - y) < 0.05 * W) { kind = "doubletap"; i++ }
      e = at(cur_f, x, y, int(0.04 * W))
      uns = late; ex = ""
      if (e) {
        ex = ", \"target\": " tj(cur_f, e); key = Ey[cur_f, e]; via = ucut(El[cur_f, e], 60)
        sc = scrollat(cur_f, x, y)
        if (sc && ((cur_s SUBSEP Ey[cur_f, sc]) in moved)) { uns = 1; ex = ex ", \"note\": \"lista rolada sem nova captura; confira o item\"" }
      } else {
        ex = ", \"point\": " fp(x, y); key = sprintf("pt@%.2f,%.2f", x / W, y / H); via = "ponto da tela"
      }
      begin(kind, via, key, ex, g1[i], uns); last_t1 = g1[i]
      if (e && Ek[cur_f, e] == "input") { tyf = cur_f; tye = e; finish(i < NG ? g0[i + 1] : 1e18)
        ty_on = 1; ty_count = 0; ty_key = Ey[tyf, tye]; ty_field = El[tyf, tye]; ty_pw = Ef[tyf, tye] ~ /password/; ty_scr = cur_s; ty_last = g1[i] }
      continue
    }
    flush_typing(t0)
    sw = ", \"start\": " fp(gx0[i], gy0[i]) ", \"end\": " fp(gx1[i], gy1[i]) ", \"ms\": " int(dur * 1000)
    if ((gx0[i] < 0.06 * W && dx > 0.12 * W) || (gx0[i] > 0.94 * W && dx < -0.12 * W)) { begin("back", "voltar (gesto)", "", "", g1[i], late); last_t1 = g1[i]; continue }
    if (gy0[i] > 0.95 * H && dy < -0.06 * H) { begin("home", "início (gesto)", "", "", g1[i], late); last_t1 = g1[i]; continue }
    if (abs(dy) >= abs(dx)) dir = dy < 0 ? "down" : "up"; else dir = dx < 0 ? "right" : "left"
    sw = sw ", \"dir\": " js(dir)
    sc = scrollat(cur_f, gx0[i], gy0[i])
    if (sc) { begin("scroll", "", "", sw ", \"in\": " tj(cur_f, sc), g1[i], late); p_inkey = Ey[cur_f, sc] }
    else { e = at(cur_f, gx0[i], gy0[i], 0); begin("drag", "", "", sw (e ? ", \"target\": " tj(cur_f, e) : ""), g1[i], late) }
    last_t1 = g1[i]
  }
  flush_typing(1e18)
  finish(1e18)
}
