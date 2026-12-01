#!/bin/bash
# Installs the game named by GAME with DepotDownloader, keeps it up to date and
# runs it. Everything lives on the volume at DATA_DIR:
#
#   $DATA_DIR/server      the game (DepotDownloader's install dir)
#   $DATA_DIR/.manifests  the depot manifests installed, one "depot_manifest" per line
#   $DATA_DIR/...         saves and config, wherever the game's script puts them
#
# A game script (games/<GAME>.sh) sets APP_ID and defines game_start, which runs
# the server in the foreground. It may also set APP_OS (linux) and define
# game_configure (before each start), game_warn <minutes> (players are told an
# update is coming), game_stop <pid> (a graceful stop; SIGINT otherwise), and
# set BACKUP_PATHS (relative to the install dir) for daily backups, with
# game_save to save the world first.
set -euo pipefail
shopt -s inherit_errexit

GAME="${GAME:?Set GAME to one of: $(find /opt/game-server/games -name '*.sh' -printf '%f ' | sed 's/\.sh//g')}"
DATA_DIR="${DATA_DIR:-/data}"
INSTALL_DIR="$DATA_DIR/server"
STATE="$DATA_DIR/.manifests"

log() { echo "[game-server] $*"; }

if [ ! -f "/opt/game-server/games/$GAME.sh" ]; then
	echo "Unknown GAME '$GAME'" >&2
	exit 1
fi

# Root only to hand the volume to the steam user, then run as steam.
if [ "$(id -u)" = 0 ]; then
	mkdir -p "$DATA_DIR"
	if [ "$(stat -c %u "$DATA_DIR")" != 1000 ] || [ -n "$(find "$DATA_DIR" -maxdepth 2 ! -user 1000 -print -quit)" ]; then
		log "Giving $DATA_DIR to the steam user"
		chown -R 1000:1000 "$DATA_DIR"
	fi
	exec gosu steam "$0" "$@"
fi

export HOME=/home/steam
# shellcheck source=/dev/null
source "/opt/game-server/games/$GAME.sh"
APP_OS="${APP_OS:-linux}"

dd_args() {
	local args=(-app "$APP_ID" -os "$APP_OS" -osarch 64 -branch "${STEAM_BRANCH:-${DEFAULT_BRANCH:-public}}" -max-downloads "${DOWNLOAD_CONCURRENCY:-8}")
	if [ -n "${STEAM_BRANCH_PASSWORD:-}" ]; then args+=(-branchpassword "$STEAM_BRANCH_PASSWORD"); fi
	printf '%s\n' "${args[@]}"
}

# The depot manifests Steam has now for this app and branch, sorted, or nothing
# if Steam couldn't be asked.
latest_manifests() {
	local dir
	dir="$(mktemp -d)"
	mapfile -t args < <(dd_args)
	if timeout 300 DepotDownloader "${args[@]}" -manifest-only -dir "$dir" >"$dir.log" 2>&1; then
		find "$dir" -maxdepth 1 -name 'manifest_*.txt' -printf '%f\n' | sed 's/^manifest_//; s/\.txt$//' | sort
	else
		log "Couldn't check Steam for updates:" >&2
		tail -5 "$dir.log" >&2
	fi
	rm -rf "$dir" "$dir.log"
}

install() {
	local want
	want="$(latest_manifests)"
	if [ -s "$STATE" ] && [ -n "$want" ] && [ "$want" = "$(cat "$STATE")" ] && [ -z "${VALIDATE:-}" ]; then
		log "Up to date"
		return
	fi
	if [ -z "$want" ] && [ -s "$STATE" ]; then
		log "Starting the installed version"
		return
	fi
	log "Downloading app $APP_ID (branch ${STEAM_BRANCH:-${DEFAULT_BRANCH:-public}})"
	mapfile -t args < <(dd_args)
	if [ -n "${VALIDATE:-}" ]; then args+=(-validate); fi
	# One line per file is a lot of log; show progress every 10% instead.
	local next=0 last=0 line pct
	DepotDownloader "${args[@]}" -dir "$INSTALL_DIR" | while IFS= read -r line; do
		if [[ "$line" =~ ^\ *([0-9]+)(\.[0-9]+)?%\  ]]; then
			pct="${BASH_REMATCH[1]}"
			# Each depot counts from 0% again.
			if [ "$pct" -lt "$last" ]; then next=0; fi
			last="$pct"
			if [ "$pct" -ge "$next" ]; then
				log "$pct% downloaded"
				next=$((pct - pct % 10 + 10))
			fi
		elif [[ "$line" != Pre-allocating\ * && "$line" != Validating\ * ]]; then
			echo "$line"
		fi
	done
	# The manifest files DepotDownloader leaves in the install dir aren't the game's.
	find "$INSTALL_DIR" -maxdepth 1 -name 'manifest_*.txt' -delete
	# Depot manifests don't carry the executable bit that DepotDownloader would
	# need: mark binaries, scripts and libraries.
	find "$INSTALL_DIR" -type f \( ! -name '*.*' -o -name '*.so' -o -name '*.so.*' -o -name '*.sh' -o -name '*.x86_64' \) \
		-not -path '*/.DepotDownloader/*' -exec chmod +x {} +
	if [ -n "$want" ]; then echo "$want" >"$STATE"; else : >"$STATE"; fi
	if declare -F game_installed >/dev/null; then game_installed; fi
}

# Steam's API looks for steamclient.so in ~/.steam/sdk64. Most apps ship one;
# for those that don't (CS2), it comes from the Steamworks SDK redist, app 1007.
find_steamclient() {
	find "$INSTALL_DIR" "$DATA_DIR/steamworks" -path '*64*' -name steamclient.so -print -quit 2>/dev/null || true
}

ensure_steamclient() {
	# Windows servers (APP_OS=windows) get theirs from games/wine.sh.
	[ "$APP_OS" = linux ] || return 0
	[ -n "$(find_steamclient)" ] && return
	log "Downloading the Steamworks SDK redist"
	DepotDownloader -app 1007 -depot 1006 -os linux -osarch 64 -dir "$DATA_DIR/steamworks" | grep -vE '^ *[0-9.]+% |^Pre-allocating ' || true
}

link_steamclient() {
	[ "$APP_OS" = linux ] || return 0
	local so
	so="$(find_steamclient)"
	if [ -n "$so" ]; then
		mkdir -p "$HOME/.steam/sdk64"
		ln -sf "$so" "$HOME/.steam/sdk64/steamclient.so"
	else
		log "No steamclient.so found; the server may not reach Steam"
	fi
}

GAME_PID=""

start() {
	ensure_steamclient
	link_steamclient
	if declare -F game_configure >/dev/null; then game_configure; fi
	log "Starting $GAME"
	# Its own process group (job control on), so a stop signal sent to the
	# container's group (tini -g) reaches only this script, which stops the
	# game gracefully, rather than killing the game and its helpers at once.
	set -m
	(cd "$INSTALL_DIR" && game_start) &
	GAME_PID=$!
	set +m
}

# When the stop under way must be done (epoch seconds); stop sets it.
STOP_DEADLINE=0
# Whether the stop under way still has time; game_stop hooks wait with it.
stop_left() { [ "$(date +%s)" -lt "$STOP_DEADLINE" ]; }

# stop [seconds]: stop the game gracefully, killing it once the seconds are
# up (STOP_TIMEOUT, the game's own default, unless given). game_stop and the
# wait after it share them.
stop() {
	[ -n "$GAME_PID" ] && kill -0 "$GAME_PID" 2>/dev/null || return 0
	local budget="${1:-${STOP_TIMEOUT:-60}}"
	STOP_DEADLINE=$(($(date +%s) + budget))
	log "Stopping $GAME (up to ${budget}s)"
	if declare -F game_stop >/dev/null; then game_stop "$GAME_PID" || true; fi
	# The game runs in a subshell; signal the server itself too.
	pkill -INT -P "$GAME_PID" 2>/dev/null || true
	kill -INT "$GAME_PID" 2>/dev/null || true
	while stop_left; do
		kill -0 "$GAME_PID" 2>/dev/null || break
		sleep 1
	done
	pkill -KILL -P "$GAME_PID" 2>/dev/null || true
	kill -KILL "$GAME_PID" 2>/dev/null || true
	wait "$GAME_PID" 2>/dev/null || true
	GAME_PID=""
}

# The container is being stopped. On Containify, CONTAINIFY_STOP_TIMEOUT is
# how long it has before it's killed (the app's stop timeout): use all of it
# but a few seconds to exit in, whatever the game's STOP_TIMEOUT says.
shutdown() {
	local budget="${STOP_TIMEOUT:-60}" limit="${CONTAINIFY_STOP_TIMEOUT:-}"
	if [[ "$limit" =~ ^[0-9]+$ ]] && [ "$limit" -gt 0 ]; then
		budget=$((limit > 10 ? limit - 5 : (limit + 1) / 2))
	fi
	stop "$budget"
	exit 0
}
trap shutdown TERM INT

mkdir -p "$INSTALL_DIR"
install
start

# A tarball of BACKUP_PATHS in $DATA_DIR/backups, keeping BACKUP_DAYS of them.
backup() {
	local dir="$DATA_DIR/backups" name
	mkdir -p "$dir"
	if declare -F game_save >/dev/null; then game_save || true; fi
	name="$dir/$(date -u +%Y-%m-%dT%H-%M-%SZ).tar.gz"
	# shellcheck disable=SC2086
	if tar -C "$INSTALL_DIR" -czf "$name.part" $BACKUP_PATHS; then
		mv "$name.part" "$name"
		log "Backed up to $name"
	else
		rm -f "$name.part"
		log "Backup failed"
	fi
	find "$dir" -name '*.tar.gz' -mtime +"$((${BACKUP_DAYS:-7} - 1))" -delete
}

# Supervise: exit when the game does, and install updates as they come out.
next_check=$(($(date +%s) + ${UPDATE_CHECK_MINUTES:-15} * 60))
next_backup=$(($(date +%s) + 24 * 3600))
while true; do
	sleep 5 &
	wait $! || true
	if ! kill -0 "$GAME_PID" 2>/dev/null; then
		set +e
		wait "$GAME_PID"
		code=$?
		set -e
		log "$GAME exited ($code)"
		exit "$code"
	fi
	if [ -n "${BACKUP_PATHS:-}" ] && [ "${BACKUP_DAYS:-7}" -gt 0 ] && [ "$(date +%s)" -ge "$next_backup" ]; then
		next_backup=$(($(date +%s) + 24 * 3600))
		backup
	fi
	if [ "${AUTO_UPDATE:-1}" = 1 ] && [ "$(date +%s)" -ge "$next_check" ]; then
		next_check=$(($(date +%s) + ${UPDATE_CHECK_MINUTES:-15} * 60))
		want="$(latest_manifests)"
		if [ -n "$want" ] && [ "$want" != "$(cat "$STATE" 2>/dev/null)" ]; then
			log "Update available"
			warn="${UPDATE_WARN_MINUTES:-5}"
			if declare -F game_warn >/dev/null && [ "$warn" -gt 0 ]; then
				game_warn "$warn" || true
				sleep $((warn * 60)) &
				wait $! || true
			fi
			stop
			install
			start
		fi
	fi
done
