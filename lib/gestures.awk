# `getevent -lt` (all input devices, device clock) -> one line per finger gesture or key.
# vars: DEV (touchscreen path) W H MAXX MAXY OFF
# getevent stamps events with CLOCK_MONOTONIC on recent Android (seconds since boot): OFF, measured with logcat
# at the start of the recording, moves them to the wall clock that the screen captures use.
#   G t0 t1 x0 y0 x1 y1 multi fx0 fy0 fx1 fy1    (pixels; f* = second finger, for pinch)
#   K t KEY_BACK|KEY_HOMEPAGE|KEY_APPSELECT
# Multitouch protocol B only reports axes that changed: a touch at the same height as the previous one comes
# without Y, so the last known position of slot 0 carries into each new touch.
function sx(v) { return hexval(v) * W / (MAXX + 1) }
function sy(v) { return hexval(v) * H / (MAXY + 1) }
BEGIN { slot = 0; down = 0; multi = 0; lx = ""; ly = "" }
{
  sub(/\r$/, "")
  if (!match($0, /^\[ *[0-9]+\.[0-9]+\]/)) next
  t = substr($0, RSTART + 1, RLENGTH - 2); gsub(/ /, "", t); t = t + 0
  if (t < 1000000000 && OFF + 0 > 0) t += OFF
  rest = substr($0, RSTART + RLENGTH)
  nf = split(rest, f, " ")
  k = 1; dev = ""
  if (f[1] ~ /:$/) { dev = substr(f[1], 1, length(f[1]) - 1); k = 2 }
  typ = f[k]; code = f[k + 1]; val = f[k + 2]
  if (typ == "EV_KEY" && (code == "KEY_BACK" || code == "KEY_HOMEPAGE" || code == "KEY_APPSELECT") && val == "UP") { printf "K\t%.3f\t%s\n", t, code; fflush(); next }
  if (dev != "" && dev != DEV) next
  if (typ != "EV_ABS") next
  if (code == "ABS_MT_SLOT") { slot = hexval(val); if (slot > 0 && down) multi = 1; next }
  if (slot == 1 && down && (code == "ABS_MT_POSITION_X" || code == "ABS_MT_POSITION_Y")) {
    if (code == "ABS_MT_POSITION_X") { v = sx(val); if (fx0 == "") fx0 = v; fx1 = v } else { v = sy(val); if (fy0 == "") fy0 = v; fy1 = v }
    next
  }
  if (slot != 0) next
  if (code == "ABS_MT_TRACKING_ID") {
    if (tolower(val) != "ffffffff") {
      down = 1; multi = 0; t0 = t; x0 = lx; y0 = ly; x1 = lx; y1 = ly; seenx = 0; seeny = 0; fx0 = fy0 = fx1 = fy1 = ""
    } else if (down) {
      down = 0
      if (x0 != "" && y0 != "") {
        if (x1 == "") x1 = x0; if (y1 == "") y1 = y0
        printf "G\t%.3f\t%.3f\t%d\t%d\t%d\t%d\t%d\t%s\t%s\t%s\t%s\n", t0, t, x0, y0, x1, y1, multi, fx0, fy0, fx1, fy1; fflush()
      }
    }
    next
  }
  if (code == "ABS_MT_POSITION_X") { v = sx(val); lx = v; if (down) { if (!seenx) { x0 = v; seenx = 1 } ; x1 = v } }
  else if (code == "ABS_MT_POSITION_Y") { v = sy(val); ly = v; if (down) { if (!seeny) { y0 = v; seeny = 1 } ; y1 = v } }
}
