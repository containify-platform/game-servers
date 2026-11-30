# shellcheck shell=bash disable=SC2034  # sourced by entrypoint.sh, which uses these
# Conan Exiles (Windows server, under Wine).
#
# SERVER_NAME, SERVER_PASSWORD, ADMIN_PASSWORD (also RCON's), MAX_PLAYERS
# (40), PVP (1/0), PORT (7777; the game also uses PORT+1), QUERY_PORT
# (27015), RCON_PORT (25575), EXTRA_ARGS. Saves are in
# $DATA_DIR/server/ConanSandbox/Saved.
APP_ID=443030
STOP_TIMEOUT=90
BACKUP_PATHS="ConanSandbox/Saved/game.db ConanSandbox/Saved/Config"
# shellcheck source=/dev/null
source /opt/game-server/games/wine.sh
EXE_DIR="$INSTALL_DIR/ConanSandbox/Binaries/Win64"

game_configure() {
	wine_prepare "$EXE_DIR"
	local cfg="$INSTALL_DIR/ConanSandbox/Saved/Config/WindowsServer"
	mkdir -p "$cfg"
	ini_set "$cfg/Engine.ini" OnlineSubsystem ServerName "${SERVER_NAME:-Conan Exiles on Containify}"
	ini_set "$cfg/Engine.ini" OnlineSubsystem ServerPassword "${SERVER_PASSWORD:-}"
	ini_set "$cfg/ServerSettings.ini" ServerSettings AdminPassword "${ADMIN_PASSWORD:?Set ADMIN_PASSWORD}"
	ini_set "$cfg/ServerSettings.ini" ServerSettings MaxPlayers "${MAX_PLAYERS:-40}"
	ini_set "$cfg/ServerSettings.ini" ServerSettings PVPEnabled "$([ "${PVP:-1}" = 1 ] && echo True || echo False)"
	ini_set "$cfg/Game.ini" RconPlugin RconEnabled 1
	ini_set "$cfg/Game.ini" RconPlugin RconPassword "$ADMIN_PASSWORD"
	ini_set "$cfg/Game.ini" RconPlugin RconPort "${RCON_PORT:-25575}"
}

# ini_set file section key value: sets key in [section], keeping the rest.
ini_set() {
	python3 - "$@" <<'PY'
import os, re, sys
path, section, key, value = sys.argv[1:5]
text = open(path, encoding="utf-8-sig").read() if os.path.exists(path) else ""
head = f"[{section}]"
lines = text.splitlines()
try:
    start = next(i for i, l in enumerate(lines) if l.strip() == head)
except StopIteration:
    lines += ["", head]
    start = len(lines) - 1
end = next((i for i in range(start + 1, len(lines)) if lines[i].startswith("[")), len(lines))
for i in range(start + 1, end):
    if re.match(rf"\s*{re.escape(key)}\s*=", lines[i]):
        lines[i] = f"{key}={value}"
        break
else:
    lines.insert(end, f"{key}={value}")
open(path, "w").write("\n".join(lines).strip("\n") + "\n")
PY
}

game_start() {
	local args=(-log -Port="${PORT:-7777}" -QueryPort="${QUERY_PORT:-27015}" -MaxPlayers="${MAX_PLAYERS:-40}")
	# shellcheck disable=SC2206
	args+=(${EXTRA_ARGS:-})
	cd "$EXE_DIR" || return 1
	wine_exec ./ConanSandboxServer-Win64-Shipping.exe "${args[@]}"
}

rcon() {
	python3 /opt/game-server/games/rcon.py "127.0.0.1:${RCON_PORT:-25575}" "$ADMIN_PASSWORD" "$1"
}

game_warn() { rcon "broadcast Server restarting for an update in $1 minutes"; }
