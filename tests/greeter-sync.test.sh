#!/bin/sh
# sh tests/greeter-sync.test.sh : the login screen's sync writes only into a real folder of the user's own
set -eu
here=$(cd "$(dirname "$0")/.." && pwd); t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
u=$(id -un); mkdir -p "$t/users" "$t/home/.config/macbar"; echo '{}' > "$t/home/.config/macbar/settings.json"; echo face > "$t/home/.face"
sed "s#^R=.*#R=$t#" "$here/PearGreeter/pearshell-greeter-sync" > "$t/sync"
run() { HOME="$t/home" XDG_CONFIG_HOME="$t/home/.config" sh "$t/sync" --quiet; }
fail() { echo "FAIL: $1"; exit 1; }

! run || fail "made a missing folder itself"
mkdir "$t/mine"; ln -s "$t/mine" "$t/users/$u"
! run || fail "followed a link"
[ -z "$(ls -A "$t/mine")" ] || fail "wrote through a link"
rm "$t/users/$u"
if [ "$(id -u)" != 0 ]; then
    sed "s#D=\"\$R/users/\$U\"#D=/usr#" "$t/sync" > "$t/sync2"; grep -q 'D=/usr;' "$t/sync2" || fail "test setup"
    ! HOME="$t/home" sh "$t/sync2" --quiet || fail "used a folder of another user"
fi
mkdir "$t/users/$u"; run || fail "own folder refused"
[ -f "$t/users/$u/profile.json" ] && [ "$(cat "$t/users/$u/avatar")" = face ] || fail "nothing synced"
echo secret > "$t/key"; chmod 600 "$t/key"; ln -s "$t/key" "$t/users/$u/extra"; run
[ "$(stat -c %a "$t/key")" = 600 ] || fail "changed the rights of a linked file"
echo "greeter-sync: ok"
