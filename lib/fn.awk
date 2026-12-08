# `xfn <name> [arg]` in bin/navloom: apply one helper to each input line (BWK awk takes no program text next to -f)
FN != "" { if (FN == "slug") print slug($0, ARG); else if (FN == "ucut") print ucut($0, ARG + 0); else if (FN == "norm") print norm($0) }
