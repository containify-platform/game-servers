# shellcheck shell=bash disable=SC2034  # sourced by entrypoint.sh, which uses these
# Project Zomboid: https://pzwiki.net/wiki/Dedicated_server
#
# SERVER_NAME (the public name), DESCRIPTION, SERVER_PASSWORD, ADMIN_PASSWORD
# (the "admin" account's, and RCON's on localhost), MAX_PLAYERS (16), PUBLIC
# (true lists it in the in-game browser), PORT (16261) and UDP_PORT (16262):
# clients are told both, so on Containify they're endpoints that listen on
# their public ports. JAVA_MEMORY (the heap, e.g. 4g; 70% of the container's
# memory by default), MODS / WORKSHOP_ITEMS (the ini's Mods= and
# WorkshopItems=, separated by semicolons). Everything is in
# $DATA_DIR/zomboid; the server's settings are
# $DATA_DIR/zomboid/Server/containify.ini.
APP_ID=380870
BACKUP_PATHS="../zomboid/Saves ../zomboid/db ../zomboid/Server"
STOP_TIMEOUT=60
ZOMBOID_DIR="$DATA_DIR/zomboid"

# The container's memory limit in MB, if it has one.
memory_limit_mb() {
	local bytes
	bytes="$(cat /sys/fs/cgroup/memory.max 2>/dev/null || true)"
	if [[ "$bytes" =~ ^[0-9]+$ ]]; then echo $((bytes / 1048576)); fi
}

game_configure() {
	mkdir -p "$ZOMBOID_DIR/Server"
	local heap="${JAVA_MEMORY:-}" limit
	if [ -z "$heap" ]; then
		limit="$(memory_limit_mb)"
		heap="$(( ${limit:-6144} * 7 / 10 ))m"
	fi
	# The launcher reads the JVM's options from here.
	python3 - "$INSTALL_DIR/ProjectZomboid64.json" "$heap" <<'PY'
import json, sys
path, heap = sys.argv[1:3]
cfg = json.load(open(path))
cfg["vmArgs"] = [a for a in cfg.get("vmArgs", []) if not a.startswith("-Xmx") and not a.startswith("-Xms")] + ["-Xms" + heap, "-Xmx" + heap]
json.dump(cfg, open(path, "w"), indent=2)
PY
	python3 - "$ZOMBOID_DIR/Server/containify.ini" <<'PY'
import os, sys
path = sys.argv[1]
lines = open(path, encoding="utf-8").read().splitlines() if os.path.exists(path) else []
env = os.environ
wanted = {
    "PublicName": env.get("SERVER_NAME") or "Project Zomboid on Containify",
    "PublicDescription": env.get("DESCRIPTION", ""),
    "Password": env.get("SERVER_PASSWORD", ""),
    "MaxPlayers": env.get("MAX_PLAYERS", "16"),
    "Public": env.get("PUBLIC", "true"),
    "DefaultPort": env.get("PORT", "16261"),
    "UDPPort": env.get("UDP_PORT", "16262"),
    "RCONPort": "27015",
    "RCONPassword": env.get("ADMIN_PASSWORD", ""),
}
for key, var in [("Mods", "MODS"), ("WorkshopItems", "WORKSHOP_ITEMS")]:
    if env.get(var):
        wanted[key] = env[var]
out, seen = [], set()
for line in lines:
    key = line.split("=", 1)[0]
    if "=" in line and key in wanted:
        out.append(f"{key}={wanted[key]}")
        seen.add(key)
    else:
        out.append(line)
out += [f"{k}={v}" for k, v in wanted.items() if k not in seen]
open(path, "w", encoding="utf-8").write("\n".join(out) + "\n")
PY
}

game_start() {
	# shellcheck disable=SC2206
	local extra=(${EXTRA_ARGS:-})
	exec ./start-server.sh -cachedir="$ZOMBOID_DIR" -servername containify \
		-adminusername admin -adminpassword "${ADMIN_PASSWORD:?Set ADMIN_PASSWORD}" \
		-port "${PORT:-16261}" -udpport "${UDP_PORT:-16262}" "${extra[@]}"
}

rcon() {
	python3 /opt/game-server/games/rcon.py "127.0.0.1:27015" "$ADMIN_PASSWORD" "$1"
}

game_warn() { rcon "servermsg \"Server restarting for an update in $1 minutes\""; }

game_stop() {
	# quit saves the world first.
	rcon quit
}
