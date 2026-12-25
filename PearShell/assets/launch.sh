#!/bin/bash
# launch.sh DIR PROGRAM [ARG...]: starts an application outside the shell's own process tree. DIR may be "".
#
# Quickshell runs with RLIMIT_RTTIME=0 (PipeWire's realtime setup) and every child inherits that limit, which kills an
# app the first time one of its threads asks for realtime scheduling. A process cannot raise the limit again, and
# "systemd-run --scope" does not help either (a scope is still our own child). A transient *service* is started by the
# user's systemd, so it gets clean limits. Without a user systemd the program is started directly.
dir="$1"; shift
[ $# -gt 0 ] || { echo "usage: launch.sh DIR PROGRAM [ARG...]" >&2; exit 2; }
[ -n "$dir" ] && [ -d "$dir" ] || dir="$HOME"

if command -v systemd-run >/dev/null 2>&1; then
    # the session's environment by NAME only: values never show up in a command line
    vars=()
    while IFS= read -r n; do
        case "$n" in
            _|SHLVL|PWD|OLDPWD|INVOCATION_ID|JOURNAL_STREAM|NOTIFY_SOCKET|LISTEN_*|WATCHDOG_*|MANAGERPID*|SYSTEMD_EXEC_PID|MEMORY_PRESSURE_*) ;;
            *) vars+=("--setenv=$n") ;;
        esac
    done < <(compgen -e)
    # ExitType=cgroup: launchers that fork and exit do not take the app down; OOMPolicy: one killed browser tab does not either.
    # Type=exec reports a program that could not be started. Without expand-environment=no systemd rewrites every "$" in the arguments.
    systemd-run --user --quiet --collect --expand-environment=no --service-type=exec --slice=app.slice --working-directory="$dir" \
        --property=ExitType=cgroup --property=OOMPolicy=continue "${vars[@]}" -- "$@" >/dev/null 2>&1 && exit 0
fi
cd "$dir" 2>/dev/null
exec setsid -f "$@" >/dev/null 2>&1 </dev/null
