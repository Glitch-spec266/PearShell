#!/bin/sh
# Each WlSessionLock instance is used once. Start a fresh IPC-capable instance per lock.
set -u

# The host desktop's own locker comes first: "lockCommand": ["program", "argument", ...] in macbar's settings.json.
cmd=$(jq -r '.lockCommand | select(type == "array" and length > 0 and all(.[]; type == "string")) | @sh' \
    "$HOME/.config/macbar/settings.json" 2>/dev/null)
if [ -n "$cmd" ]; then
    eval "set -- $cmd"          # @sh quotes every argument
    command -v "$1" >/dev/null 2>&1 && exec "$@"
    printf 'lockCommand: %s was not found, locking with PearLock instead\n' "$1" >&2
fi

get_state() {
    qs -c PearLock ipc call lockscreen state 2>/dev/null || true
}

lock_now() {
    exec qs -c PearLock ipc call lockscreen lock
}

state=$(get_state)
case "$state" in
    ready)
        lock_now
        ;;
    busy)
        # Already locked or currently entering the lock; don't start a competing locker.
        exit 0
        ;;
    stopping)
        # Unlock animation completed, but the prior WlSessionLock process is still exiting.
        tries=0
        while [ "$state" = "stopping" ] && [ "$tries" -lt 60 ]; do
            sleep 0.1
            state=$(get_state)
            tries=$((tries + 1))
        done
        if [ "$state" = "stopping" ]; then
            printf '%s\n' 'PearLock is still shutting down; try the lock key again in a moment.' >&2
            exit 1
        fi
        ;;
esac

# No live IPC endpoint: create a new instance, wait for it, then request the lock.
PEARLOCK_DAEMON=1 qs -c PearLock >/dev/null 2>&1 &
daemon_pid=$!
tries=0
while [ "$tries" -lt 60 ]; do
    state=$(get_state)
    case "$state" in
        ready) lock_now ;;
        busy) exit 0 ;;
    esac
    if ! kill -0 "$daemon_pid" 2>/dev/null; then
        break
    fi
    sleep 0.1
    tries=$((tries + 1))
done

printf '%s\n' 'PearLock IPC did not become ready. Check that Quickshell can load the PearLock config.' >&2
exit 1
