# Shared awk helpers. Run with LC_ALL=C: strings are handled as bytes and UTF-8 passes through untouched.

function trim(s) { sub(/^[ \t\r\n]+/, "", s); sub(/[ \t\r\n]+$/, "", s); return s }

# lowercase, including the accented capitals of Portuguese and Spanish (UTF-8, two bytes each)
function lc(s) {
  s = tolower(s)
  gsub(/Á/, "á", s); gsub(/À/, "à", s); gsub(/Â/, "â", s); gsub(/Ã/, "ã", s); gsub(/Ä/, "ä", s)
  gsub(/É/, "é", s); gsub(/Ê/, "ê", s); gsub(/È/, "è", s); gsub(/Í/, "í", s); gsub(/Î/, "î", s)
  gsub(/Ó/, "ó", s); gsub(/Ô/, "ô", s); gsub(/Õ/, "õ", s); gsub(/Ö/, "ö", s); gsub(/Ò/, "ò", s)
  gsub(/Ú/, "ú", s); gsub(/Û/, "û", s); gsub(/Ü/, "ü", s); gsub(/Ç/, "ç", s); gsub(/Ñ/, "ñ", s)
  return s
}

function noaccent(s) {
  s = lc(s)
  gsub(/á|à|â|ã|ä/, "a", s); gsub(/é|ê|è/, "e", s); gsub(/í|î/, "i", s); gsub(/ó|ô|õ|ö|ò/, "o", s)
  gsub(/ú|û|ü/, "u", s); gsub(/ç/, "c", s); gsub(/ñ/, "n", s)
  return s
}

# cut to at most n bytes without splitting a UTF-8 character
function ucut(s, n,   c) {
  if (length(s) <= n) return s
  while (n > 0 && substr(s, n + 1, 1) ~ /[\200-\277]/) n--
  return substr(s, 1, n)
}

# label used in keys and signatures: lowercase, single spaces, numbers folded to '#'
function norm(s) {
  s = lc(s); gsub(/[ \t\r\n]+/, " ", s); s = trim(s)
  gsub(/[0-9]+([.,][0-9]+)*/, "#", s)
  return s
}

function slug(s, fallback) {
  s = noaccent(s); gsub(/[^a-z0-9]+/, "-", s); gsub(/^-+|-+$/, "", s)
  s = substr(s, 1, 48); gsub(/-+$/, "", s)
  return s == "" ? fallback : s
}

function js(s) {
  gsub(/\\/, "\\\\", s); gsub(/"/, "\\\"", s); gsub(/\t/, "\\t", s); gsub(/\r/, "\\r", s); gsub(/\n/, "\\n", s)
  return "\"" s "\""
}

function hexval(s,   i, c, v) {
  s = tolower(s); v = 0
  for (i = 1; i <= length(s); i++) { c = index("0123456789abcdef", substr(s, i, 1)); if (!c) break; v = v * 16 + c - 1 }
  return v
}

function _ordinit(   i) { for (i = 1; i < 256; i++) _ORD[sprintf("%c", i)] = i; _ORDOK = 1 }
function hash8(s,   i, h) {
  if (!_ORDOK) _ordinit()
  h = 5381
  for (i = 1; i <= length(s); i++) h = (h * 33 + _ORD[substr(s, i, 1)]) % 4294967296
  return sprintf("%08x", h)
}

function round3(v) { return int(v * 1000 + (v < 0 ? -0.5 : 0.5)) / 1000 }
function abs(v) { return v < 0 ? -v : v }

