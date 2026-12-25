#!/bin/sh
# Prints the facts shown by "About This Mac" as key=value lines (read by AboutApp.qml).
# Everything comes from the running system: DMI, /proc, the panel's EDID, os-release. Nothing needs root; what cannot be
# read is left out.

dmi() { cat "/sys/class/dmi/id/$1" 2>/dev/null | tr -d '\n'; }
junk() { # empty or placeholder text that firmware vendors leave in DMI
    case "$(printf %s "$1" | tr 'A-Z' 'a-z')" in
        ""|none|"not applicable"|"not specified"|unknown*|*"to be filled"*|*"o.e.m"*|*"system product"*|*"system version"*|*"default string"*|*"type1productconfigid"*|"n/a"|"-") return 0 ;;
    esac
    return 1
}
clean_vendor() { printf %s "$1" | sed -e 's/,\? *\(Inc\|INC\|Corporation\|CORPORATION\|Corp\|CO\.\?, *LTD\|Co\., *Ltd\|Computer\|COMPUTER\)\.\?//g' -e 's/  */ /g' -e 's/^ //; s/ $//'; }

[ -r /etc/os-release ] && . /etc/os-release || { [ -r /usr/lib/os-release ] && . /usr/lib/os-release; }

# ── model ──
vendor=$(dmi sys_vendor); pname=$(dmi product_name); pver=$(dmi product_version)
bvendor=$(dmi board_vendor); bname=$(dmi board_name)
model=""
if ! junk "$pname"; then
    model="$pname"
    # Lenovo keeps the marketing name ("ThinkPad X1 Carbon Gen 11") in product_version, and a code (21HM...) in product_name
    if ! junk "$pver" && printf %s "$vendor" | grep -qi lenovo; then model="$pver"; fi
elif ! junk "$bname"; then
    model="$(clean_vendor "$bvendor") $bname"; junk "$bvendor" && model="$bname"
fi
printf 'model=%s\n' "$model"

kind=computer
case "$(dmi chassis_type)" in 8|9|10|14|30|31|32) kind=laptop ;; esac
ls /sys/class/power_supply/BAT* >/dev/null 2>&1 && kind=laptop
printf 'kind=%s\n' "$kind"

# the line under the name: the size of the built-in screen (EDID bytes 21 and 22 hold it in cm)
for e in /sys/class/drm/card*-eDP-*/edid; do
    [ "$(cat "${e%/edid}/status" 2>/dev/null)" = connected ] || continue
    od -An -tu1 -j21 -N2 "$e" 2>/dev/null | awk '$1 > 0 && $2 > 0 { printf "sub=%.0f-inch\n", sqrt($1 * $1 + $2 * $2) / 2.54 }'
    break
done

s=$(dmi product_serial); junk "$s" || printf 'serial=%s\n' "$s"

# ── processor ──
cpu=$(awk -F: '/^model name/ {print $2; exit}' /proc/cpuinfo 2>/dev/null)
[ -n "$cpu" ] || cpu=$(lscpu 2>/dev/null | sed -n 's/^Model name: *//p' | head -n1)
[ -n "$cpu" ] || cpu=$(awk -F: '/^(Hardware|Processor|cpu model)/ {print $2; exit}' /proc/cpuinfo 2>/dev/null)
cpu=$(printf %s "$cpu" | sed -e 's/(R)//g; s/(TM)//g; s/ CPU / /; s/ CPU$//; s/ @ .*//; s/ with Radeon.*//; s/ w\/ .*//; s/  */ /g; s/^ //; s/ $//')
printf 'cpu=%s\n' "$cpu"

# ── memory (MemTotal is a little below the installed size: round up to the usual module sizes) ──
awk '/^MemTotal/ {
    g = $2 / 1048576
    n = split("1 2 3 4 6 8 12 16 24 32 48 64 96 128 192 256 384 512 768 1024", s, " ")
    r = int(g + 0.5)
    for (i = 1; i <= n; i++) if (s[i] >= g) { r = s[i]; break }
    printf "mem=%d GB\n", r }' /proc/meminfo
# ── system ──
osname="${NAME:-Linux}"
osname=$(printf %s "$osname" | sed -e 's/ GNU\/Linux$//; s/ Linux$//')
osver="${VERSION:-${VERSION_ID:-}}"
if [ -z "$osver" ]; then case "${BUILD_ID:-}" in rolling|"") osver="Rolling Release" ;; *) osver="$BUILD_ID" ;; esac; fi
printf 'osname=%s\nosver=%s\n' "$osname" "$osver"
