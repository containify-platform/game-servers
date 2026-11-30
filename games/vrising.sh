# shellcheck shell=bash disable=SC2034  # sourced by entrypoint.sh, which uses these
# V Rising (Windows server, under Wine).
#
# SERVER_NAME, DESCRIPTION, SERVER_PASSWORD, MAX_PLAYERS (40), SAVE_NAME
# (world1), PRESET (a GameSettingsPreset such as StandardPvP, StandardPvE,
# DuoPvP, HardcorePvP), DIFFICULTY (a GameDifficultyPreset: Difficulty_Easy,
# Difficulty_Normal, Difficulty_Brutal), RCON_PASSWORD, PORT (9876),
# QUERY_PORT (9877). ServerHostSettings.json is written from these at each
# start, keeping other keys; ServerGameSettings.json is yours to edit. Saves are
# in $DATA_DIR/vrising.
APP_ID=1829350
BACKUP_PATHS="../vrising/Saves"
# shellcheck source=/dev/null
source /opt/game-server/games/wine.sh

game_configure() {
	wine_prepare "$INSTALL_DIR"
	mkdir -p "$DATA_DIR/vrising/Settings"
	python3 - "$DATA_DIR/vrising/Settings/ServerHostSettings.json" "$INSTALL_DIR/VRisingServer_Data/StreamingAssets/Settings/ServerHostSettings.json" <<'PY'
import json, os, sys
path, default = sys.argv[1:3]
src = path if os.path.exists(path) else default
cfg = json.load(open(src, encoding="utf-8-sig"))
env = os.environ
cfg.update({
    "Name": env.get("SERVER_NAME") or "V Rising on Containify",
    "Description": env.get("DESCRIPTION", ""),
    "Port": int(env.get("PORT", "9876")),
    "QueryPort": int(env.get("QUERY_PORT", "9877")),
    "MaxConnectedUsers": int(env.get("MAX_PLAYERS", "40")),
    "SaveName": env.get("SAVE_NAME") or "world1",
    "Password": env.get("SERVER_PASSWORD", ""),
    "ListOnSteam": False,
    "ListOnEOS": False,
    "GameSettingsPreset": env.get("PRESET", ""),
    "GameDifficultyPreset": env.get("DIFFICULTY", ""),
})
rcon = env.get("RCON_PASSWORD", "")
cfg["Rcon"] = {"Enabled": bool(rcon), "Port": 25575, "Password": rcon}
json.dump(cfg, open(path, "w"), indent=2)
PY
	if [ ! -f "$DATA_DIR/vrising/Settings/ServerGameSettings.json" ]; then
		cp "$INSTALL_DIR/VRisingServer_Data/StreamingAssets/Settings/ServerGameSettings.json" "$DATA_DIR/vrising/Settings/"
	fi
}

game_start() {
	cd "$INSTALL_DIR" || return 1
	export SteamAppId=1604030
	wine_exec ./VRisingServer.exe -batchmode -nographics \
		-persistentDataPath "Z:${DATA_DIR//\//\\}\\vrising" -logFile -
}

game_warn() {
	[ -n "${RCON_PASSWORD:-}" ] || return 1
	python3 /opt/game-server/games/rcon.py 127.0.0.1:25575 "$RCON_PASSWORD" "announcerestart $1"
}
