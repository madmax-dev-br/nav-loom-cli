# Find an element on a screen file (stdin).
#   MODE=resolve  Q = eN | #resource-id | x,y | text      (what the agent typed)
#   MODE=target   KEY RID LABEL KIND PATHV GROUP          (a recorded component; pixels never used)
#   MODE=at       X Y REACH                               (component under a finger, drawn on top)
#   MODE=scroll   X Y                                     (scroll container under a point)
# Prints the E line found, "P<TAB>x<TAB>y" for a point, or nothing.

function pathgt(a, b,   pa, pb, na, nb, i) {
  na = split(a, pa, "/"); nb = split(b, pb, "/")
  for (i = 1; i <= na && i <= nb; i++) if (pa[i] + 0 != pb[i] + 0) return pa[i] + 0 > pb[i] + 0
  return na > nb
}
function area(i) { return (x2[i] - x1[i]) * (y2[i] - y1[i]) }
function inside(i, x, y, r) { return x1[i] - r <= x && x <= x2[i] + r && y1[i] - r <= y && y <= y2[i] + r }

BEGIN { FS = "\t" }
$1 == "I" { info[$2] = $3; next }
$1 == "E" {
  n++; L[n] = $0; eid[n] = $2; kind[n] = $3; act[n] = $4; key[n] = $5; lab[n] = $6; rid[n] = $7
  x1[n] = $8; y1[n] = $9; x2[n] = $10; y2[n] = $11; path[n] = $12; grp[n] = $14
}
END {
  if (MODE == "resolve") {
    q = Q
    if (q ~ /^e[0-9]+$/) { for (i = 1; i <= n; i++) if (eid[i] == q) { print L[i]; exit } ; exit }
    if (q ~ /^#/) { r = substr(q, 2); for (i = 1; i <= n; i++) if (rid[i] == r && act[i] != "") { print L[i]; exit }
                    for (i = 1; i <= n; i++) if (rid[i] == r) { print L[i]; exit } ; exit }
    if (q ~ /^[0-9.]+,[0-9.]+$/) {
      split(q, xy, ",")
      if (q ~ /\./ && xy[1] <= 1 && xy[2] <= 1) { xy[1] = int(xy[1] * info["w"]); xy[2] = int(xy[2] * info["h"]) }
      print "P\t" int(xy[1]) "\t" int(xy[2]); exit
    }
    ql = norm(q)
    for (i = 1; i <= n; i++) if (act[i] != "" && norm(lab[i]) == ql) { print L[i]; exit }
    for (i = 1; i <= n; i++) if (act[i] != "" && index(norm(lab[i]), ql)) { print L[i]; exit }
    for (i = 1; i <= n; i++) if (norm(lab[i]) == ql || index(norm(lab[i]), ql)) { print L[i]; exit }
    exit
  }
  if (MODE == "target") {
    ll = LABEL == "" ? "" : lc(trim(LABEL))
    for (t = 1; t <= 6; t++) for (i = 1; i <= n; i++) {
      ok = 0
      if (t == 1) ok = KEY != "" && key[i] == KEY
      else if (t == 2) ok = RID != "" && rid[i] == RID && (LABEL == "" || lab[i] == LABEL)
      else if (t == 3) ok = RID != "" && rid[i] == RID
      else if (t == 4) ok = PATHV != "" && path[i] == PATHV && kind[i] == KIND
      else if (t == 5) ok = ll != "" && lc(trim(lab[i])) == ll && act[i] != ""
      else ok = GROUP != "" && grp[i] == GROUP
      if (ok) { print L[i]; exit }
    }
    exit
  }
  if (MODE == "at") {
    best = 0
    for (i = 1; i <= n; i++) if (kind[i] != "scroll" && act[i] != "" && inside(i, X, Y, 0)) if (!best || pathgt(path[i], path[best])) best = i
    if (!best && REACH > 0) {
      bd = -1
      for (i = 1; i <= n; i++) if (kind[i] != "scroll" && act[i] != "" && inside(i, X, Y, REACH)) {
        dx = x1[i] - X; if (X - x2[i] > dx) dx = X - x2[i]; if (dx < 0) dx = 0
        dy = y1[i] - Y; if (Y - y2[i] > dy) dy = Y - y2[i]; if (dy < 0) dy = 0
        if (bd < 0 || dx * dx + dy * dy < bd) { bd = dx * dx + dy * dy; best = i }
      }
    }
    if (!best) for (i = 1; i <= n; i++) if (kind[i] != "scroll" && inside(i, X, Y, 0)) if (!best || area(i) < area(best)) best = i
    if (best) print L[best]
    exit
  }
  if (MODE == "scroll") {
    best = 0
    for (i = 1; i <= n; i++) if (kind[i] == "scroll" && inside(i, X, Y, 0)) if (!best || area(i) < area(best)) best = i
    if (best) print L[best]
    exit
  }
}
