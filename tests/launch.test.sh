#!/bin/bash
# bash tests/launch.test.sh: arguments, environment, directory and limits survive launch.sh (needs a user systemd)
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
mkdir "$t/a dir"
cat > "$t/probe" <<'EOF'
#!/bin/bash
{ printf '%s\n' "$@"; echo "env=$PROBE_VAR"; echo "dir=$PWD"; echo "rttime=$(ulimit -R)"; } > "$PROBE_OUT.tmp"
mv "$PROBE_OUT.tmp" "$PROBE_OUT"
EOF
chmod +x "$t/probe"
( ulimit -R 0; PROBE_OUT="$t/out" PROBE_VAR='x "y" $HOME' bash "$here/PearShell/assets/launch.sh" "$t/a dir" "$t/probe" 'a b' '$(id)' "it's" )
for _ in $(seq 50); do [ -f "$t/out" ] && break; sleep 0.1; done
diff - "$t/out" <<EOF
a b
\$(id)
it's
env=x "y" \$HOME
dir=$t/a dir
rttime=unlimited
EOF
echo "launch: ok"
