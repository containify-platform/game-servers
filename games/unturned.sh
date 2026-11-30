# shellcheck shell=bash disable=SC2034  # sourced by entrypoint.sh, which uses these
# Unturned: https://docs.smartlydressedgames.com/en/stable/servers/server-hosting.html
#
# GSLT (Game Server Login Token, app 304930: players join with the server
# code Steam gives it, through Fake IP, since the assigned public port can't be
# used for a direct join), SERVER_NAME, MAP (PEI, Washington, Russia, ...),
# MAX_PLAYERS, SERVER_PASSWORD, MODE (Easy, Normal, Hard), PVP (1/0),
# PERSPECTIVE (Both, First, Third, Vehicle), OWNER (a Steam ID 64, made admin),
# DESCRIPTION. Saves are in $DATA_DIR/server/Servers/containify.
APP_ID=1110390
BACKUP_PATHS="Servers/containify"

game_configure() {
	local dir="$INSTALL_DIR/Servers/containify"
	mkdir -p "$dir/Server"
	{
		echo "Name ${SERVER_NAME:-Unturned on Containify}"
		echo "Map ${MAP:-PEI}"
		echo "MaxPlayers ${MAX_PLAYERS:-24}"
		echo "Port 27015"
		echo "Mode ${MODE:-Normal}"
		echo "Perspective ${PERSPECTIVE:-Both}"
		if [ "${PVP:-1}" = 1 ]; then echo "PvP"; else echo "PvE"; fi
		if [ -n "${SERVER_PASSWORD:-}" ]; then echo "Password $SERVER_PASSWORD"; fi
		if [ -n "${OWNER:-}" ]; then echo "Owner $OWNER"; fi
	} >"$dir/Server/Commands.dat"
	# Config.txt has blocks (Browser { ... }); the server fills in the rest
	# and keeps what's set.
	python3 - "$dir/Config.txt" <<'PY'
import os, re, sys
path = sys.argv[1]
text = open(path, encoding="utf-8-sig").read() if os.path.exists(path) else "Version 1\n\nBrowser\n{\n}\n\nServer\n{\n}\n"
def put(text, block, key, value):
    m = re.search(r"^" + block + r"\n\{\n(.*?)^\}", text, re.S | re.M)
    if not m:
        return text + f"\n{block}\n{{\n\t{key} {value}\n}}\n"
    body = m.group(1)
    line = re.compile(r"^\t" + key + r"(?: .*)?$", re.M)
    body = line.sub(f"\t{key} {value}", body) if line.search(body) else body + f"\t{key} {value}\n"
    return text[: m.start(1)] + body + text[m.end(1):]
env = os.environ
text = put(text, "Browser", "Login_Token", env.get("GSLT", ""))
if env.get("DESCRIPTION"):
    text = put(text, "Browser", "Desc_Server_List", env["DESCRIPTION"].replace("\n", " "))
text = put(text, "Server", "Use_FakeIP", "true")
open(path, "w", encoding="utf-8").write(text)
PY
}

game_start() {
	export LD_LIBRARY_PATH="$INSTALL_DIR/linux64:${LD_LIBRARY_PATH:-}" TERM=xterm
	exec ./Unturned_Headless.x86_64 -batchmode -nographics -logfile - +InternetServer/containify
}
