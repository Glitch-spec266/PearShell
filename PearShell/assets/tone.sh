#!/bin/sh
# Prints "<brightness> <spread>" (both 0..1) of the strip of the wallpaper under the menu bar, read by MacBar.qml.
#   tone.sh PICTURE SCREEN_W SCREEN_H BAR_H
# The picture is scaled to fill the screen and centred, as the wallpaper itself is, at an eighth of the size.
w=$(( ($2 + 7) / 8 )); h=$(( ($3 + 7) / 8 )); b=$(( ($4 + 7) / 8 ))
m=magick; command -v magick >/dev/null 2>&1 || m=convert
"$m" -define "jpeg:size=$(( w * 2 ))x$(( h * 2 ))" "$1[0]" -alpha off -resize "${w}x${h}^" -gravity center -extent "${w}x${h}" \
    -gravity north -crop "${w}x${b}+0+0" +repage \
    -colorspace Gray -format '%[fx:mean] %[fx:standard_deviation]' info: 2>/dev/null
