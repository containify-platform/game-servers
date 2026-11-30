# shellcheck shell=bash disable=SC2034  # sourced by entrypoint.sh, which uses these
# Palworld: https://docs.palworldgame.com/
#
# PORT (8211), PLAYERS, SERVER_NAME, SERVER_DESCRIPTION, SERVER_PASSWORD,
# ADMIN_PASSWORD, CROSSPLAY_PLATFORMS ("(Steam,Xbox,PS5,Mac)"), DIFFICULTY,
# DEATH_PENALTY, EXP_RATE, and PAL_SETTINGS for anything else in
# PalWorldSettings.ini ("Key=Value,Key=Value", values as the ini writes them).
# The REST API stays on localhost:8212 for saves and update warnings. The world
# is backed up daily to $DATA_DIR/backups, kept BACKUP_DAYS (7).
APP_ID=2394010
BACKUP_PATHS="Pal/Saved/SaveGames"
SETTINGS_DIR="$INSTALL_DIR/Pal/Saved/Config/LinuxServer"

game_configure() {
	mkdir -p "$SETTINGS_DIR"
	local ini="$SETTINGS_DIR/PalWorldSettings.ini"
	[ -s "$ini" ] || cp "$INSTALL_DIR/DefaultPalWorldSettings.ini" "$ini"
	# Quoted values are strings in the ini; the rest are written as they are.
	python3 - "$ini" <<'EOF'
import os, re, sys

path = sys.argv[1]
text = open(path).read()
m = re.search(r"OptionSettings=\((.*)\)", text)
body = m.group(1) if m else ""

# Split on commas outside quotes and parentheses.
pairs, depth, quoted, cur = [], 0, False, ""
for ch in body:
    if ch == '"':
        quoted = not quoted
    elif not quoted and ch == "(":
        depth += 1
    elif not quoted and ch == ")":
        depth -= 1
    if ch == "," and depth == 0 and not quoted:
        pairs.append(cur); cur = ""
    else:
        cur += ch
if cur:
    pairs.append(cur)
settings = dict(p.split("=", 1) for p in pairs if "=" in p)

def q(v):
    return '"' + v.replace('"', "") + '"'

env = os.environ
wanted = {
    "ServerName": q(env.get("SERVER_NAME", "Palworld on Containify")),
    "ServerDescription": q(env.get("SERVER_DESCRIPTION", "")),
    "ServerPassword": q(env.get("SERVER_PASSWORD", "")),
    "AdminPassword": q(env.get("ADMIN_PASSWORD", "")),
    "ServerPlayerMaxNum": env.get("PLAYERS", "16"),
    "PublicPort": env.get("PORT", "8211"),
    "RESTAPIEnabled": "True",
    "RESTAPIPort": "8212",
    "RCONEnabled": "False",
    "bShowPlayerList": "True",
}
for key, var in [("CrossplayPlatforms", "CROSSPLAY_PLATFORMS"), ("Difficulty", "DIFFICULTY"),
                 ("DeathPenalty", "DEATH_PENALTY"), ("ExpRate", "EXP_RATE")]:
    if env.get(var):
        wanted[key] = env[var]
for pair in filter(None, env.get("PAL_SETTINGS", "").split(",")):
    if "=" in pair:
        k, v = pair.split("=", 1)
        wanted[k.strip()] = v.strip()
settings.update(wanted)

line = "OptionSettings=(" + ",".join(f"{k}={v}" for k, v in settings.items()) + ")"
open(path, "w").write("[/Script/Pal.PalGameWorldSettings]\n" + line + "\n")
EOF
}

game_start() {
	# -multihome=:: binds [::] (dual-stack) instead of 0.0.0.0: Containify
	# delivers players over IPv6.
	exec ./Pal/Binaries/Linux/PalServer-Linux-Shipping Pal \
		-port="${PORT:-8211}" -players="${PLAYERS:-16}" -multihome=:: \
		-useperfthreads -NoAsyncLoadingThread -UseMultithreadForDS
}

pal_api() {
	curl -fsS -m 10 -u "admin:${ADMIN_PASSWORD:-}" -H 'Content-Type: application/json' \
		-X POST "http://127.0.0.1:8212/v1/api/$1" -d "${2:-{\}}" >/dev/null
}

game_save() {
	pal_api save
}

game_warn() {
	pal_api announce "{\"message\":\"Server restarting for an update in $1 minutes\"}"
}

game_stop() {
	pal_api save && sleep 5
	pal_api shutdown '{"waittime":1,"message":"Restarting"}' || return 1
	for _ in $(seq 1 30); do kill -0 "$1" 2>/dev/null || return 0; sleep 1; done
}
