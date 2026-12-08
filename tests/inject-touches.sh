#!/usr/bin/env bash
# Emulator only (adb root): writes real touchscreen events with sendevent, so `getevent` sees them as a
# person's touches. Usage: inject-touches.sh <serial> <device> <scenario file>
# Scenario lines (pixels on a 1080x2400 screen, max axis 32767):
#   pause S | tap X Y | long X Y MS | double X Y | swipe X0 Y0 X1 Y1 MS | pinch CX CY D0 D1 MS
set -e
S="$1"; DEV="$2"; SC="$3"; W=${W:-1080}; H=${H:-2400}; MAX=${MAX:-32767}
ax() { echo $(( $1 * MAX / W )); }; ay() { echo $(( $2 * MAX / H )); }
id=100; out=""; burst=""
# one struct input_event (arm64: 16 bytes of time the kernel fills in, u16 type, u16 code, s32 value) as octal escapes;
# a whole frame goes out in one printf, so a gesture keeps close to its intended timing
le() { local v=$1 n=$2 i; [ "$v" -lt 0 ] && v=$(( v + 4294967296 )); for i in $(seq 1 "$n"); do burst="$burst$(printf '\\%03o' $(( v % 256 )))"; v=$(( v / 256 )); done; }
ev() { burst="$burst\\000\\000\\000\\000\\000\\000\\000\\000\\000\\000\\000\\000\\000\\000\\000\\000"; le "$1" 2; le "$2" 2; le "$3" 4; }
syn() { ev 0 0 0; out="$out printf '$burst' > $DEV;"; burst=""; }
# the emulator's virtio touchscreen ignores a contact without pressure
down() { id=$((id + 1)); ev 3 47 0; ev 3 57 $id; ev 3 53 $(( $1 * MAX / W )); ev 3 54 $(( $2 * MAX / H )); ev 3 58 100; ev 3 48 5; syn; }
move() { ev 3 47 0; ev 3 53 $(( $1 * MAX / W )); ev 3 54 $(( $2 * MAX / H )); syn; }
up() { ev 3 47 0; ev 3 58 0; ev 3 57 -1; syn; }
while read -r a b c d e f; do
  case "$a" in
    pause) out="$out sleep $b;" ;;
    tap) down $b $c; out="$out sleep 0.06;"; up ;;
    long) down $b $c; out="$out sleep $(awk -v m=$d 'BEGIN{print m/1000}');"; up ;;
    double) down $b $c; out="$out sleep 0.05;"; up; out="$out sleep 0.12;"; down $b $c; out="$out sleep 0.05;"; up ;;
    swipe) n=4; down $b $c; for k in 1 2 3 4; do
             out="$out sleep $(awk -v m=$f -v n=$n 'BEGIN{printf "%.3f", m/1000/n}');"
             move $(( b + (d - b) * k / n )) $(( c + (e - c) * k / n )); done; up ;;
    pinch) id=$((id + 1)); ev 3 47 0; ev 3 57 $id; ev 3 53 $(( (b - d) * MAX / W )); ev 3 54 $(( c * MAX / H )); ev 3 58 100
           id=$((id + 1)); ev 3 47 1; ev 3 57 $id; ev 3 53 $(( (b + d) * MAX / W )); ev 3 54 $(( c * MAX / H )); ev 3 58 100; syn
           for k in 1 2 3 4 5 6; do r=$(( d + (e - d) * k / 6 )); out="$out sleep $(awk -v m=$f 'BEGIN{printf "%.3f", m/6000}');"
             ev 3 47 0; ev 3 53 $(( (b - r) * MAX / W )); ev 3 47 1; ev 3 53 $(( (b + r) * MAX / W )); syn; done
           ev 3 47 1; ev 3 58 0; ev 3 57 -1; ev 3 47 0; ev 3 58 0; ev 3 57 -1; syn ;;
  esac
done < "$SC"
"${ADB:-adb}" -s "$S" shell "$out"
