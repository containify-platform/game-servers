# shellcheck shell=bash disable=SC2034  # sourced by entrypoint.sh, which uses these
# Enshrouded (Windows server, under Wine).
#
# SERVER_NAME, SERVER_PASSWORD (the "Friend" group's), ADMIN_PASSWORD (the
# "Admin" group's), MAX_PLAYERS (16), PRESET (Default, Relaxed, Hard,
# Survival), QUERY_PORT (15637: the game and the query share it).
# enshrouded_server.json is
# written from these at each start, keeping other keys. Saves are in
# $DATA_DIR/server/savegame.
APP_ID=2278520
BACKUP_PATHS="savegame"
# shellcheck source=/dev/null
source /opt/game-server/games/wine.sh

game_configure() {
	wine_prepare "$INSTALL_DIR"
	python3 - "$INSTALL_DIR/enshrouded_server.json" <<'PY'
import json, os, sys
path = sys.argv[1]
cfg = json.load(open(path, encoding="utf-8-sig")) if os.path.exists(path) else {}
env = os.environ
cfg.update({
    "name": env.get("SERVER_NAME") or "Enshrouded on Containify",
    "saveDirectory": "./savegame",
    "logDirectory": "./logs",
    "ip": "0.0.0.0",
    "queryPort": int(env.get("QUERY_PORT", "15637")),
    "slotCount": int(env.get("MAX_PLAYERS", "16")),
    "gameSettingsPreset": env.get("PRESET") or "Default",
})
cfg.pop("password", None)
cfg.pop("gamePort", None)
groups = []
if env.get("ADMIN_PASSWORD"):
    groups.append({"name": "Admin", "password": env["ADMIN_PASSWORD"], "canKickBan": True,
                   "canAccessInventories": True, "canEditBase": True, "canExtendBase": True,
                   "reservedSlots": 0})
groups.append({"name": "Friend", "password": env.get("SERVER_PASSWORD", ""), "canKickBan": False,
               "canAccessInventories": True, "canEditBase": True, "canExtendBase": True,
               "reservedSlots": 0})
cfg["userGroups"] = groups
json.dump(cfg, open(path, "w"), indent=2)
PY
}

game_start() {
	cd "$INSTALL_DIR" || return 1
	# The server logs to a file; follow it so the logs show it.
	mkdir -p logs
	tail -n0 -F logs/enshrouded_server.log 2>/dev/null &
	wine_exec ./enshrouded_server.exe
}
