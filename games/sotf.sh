# shellcheck shell=bash disable=SC2034  # sourced by entrypoint.sh, which uses these
# Sons of the Forest (Windows server, under Wine).
#
# SERVER_NAME, SERVER_PASSWORD, OWNERS (Steam IDs, comma-separated: admins),
# MAX_PLAYERS (8), GAME_MODE (Normal, Hard,
# HardSurvival, Peaceful, Creative), PORT (8766), QUERY_PORT (27016),
# BLOBSYNC_PORT (9700). dedicatedserver.cfg is written from these at each
# start, keeping other keys. Saves are in $DATA_DIR/sotf/Saves.
APP_ID=2465200
BACKUP_PATHS="../sotf/Saves"
# shellcheck source=/dev/null
source /opt/game-server/games/wine.sh

game_configure() {
	wine_prepare "$INSTALL_DIR"
	# Without it the server's self-test writes it and waits for a restart.
	echo 1326470 >"$INSTALL_DIR/steam_appid.txt"
	mkdir -p "$DATA_DIR/sotf"
	# Same for the owners list (Steam IDs, one per line: OWNERS, comma-separated).
	tr ',' '\n' <<<"${OWNERS:-}" | sed '/^ *$/d' >"$DATA_DIR/sotf/ownerswhitelist.txt"
	python3 - "$DATA_DIR/sotf/dedicatedserver.cfg" <<'PY'
import json, os, sys
path = sys.argv[1]
cfg = json.load(open(path, encoding="utf-8-sig")) if os.path.exists(path) else {}
env = os.environ
cfg.update({
    "IpAddress": "0.0.0.0",
    "GamePort": int(env.get("PORT", "8766")),
    "QueryPort": int(env.get("QUERY_PORT", "27016")),
    "BlobSyncPort": int(env.get("BLOBSYNC_PORT", "9700")),
    "ServerName": env.get("SERVER_NAME") or "Sons of the Forest on Containify",
    "MaxPlayers": int(env.get("MAX_PLAYERS", "8")),
    "Password": env.get("SERVER_PASSWORD", ""),
    "LanOnly": False,
    "SaveSlot": int(env.get("SAVE_SLOT", "1")),
    "SaveMode": "Continue",
    "GameMode": env.get("GAME_MODE") or "Normal",
    "SaveInterval": 600,
    "IdleDayCycleSpeed": 0.0,
    "IdleTargetFramerate": 5,
    "ActiveTargetFramerate": 60,
    "LogFilesEnabled": False,
    "TimestampLogFilenames": True,
    "TimestampLogEntries": True,
    "SkipNetworkAccessibilityTest": True,
})
json.dump(cfg, open(path, "w"), indent=2)
PY
}

game_start() {
	cd "$INSTALL_DIR" || return 1
	wine_exec ./SonsOfTheForestDS.exe -userdatapath "Z:${DATA_DIR//\//\\}\\sotf" -dedicatedserver.SkipNetworkAccessibilityTest true
}
