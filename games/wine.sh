# shellcheck shell=bash disable=SC2034  # sourced by the Windows games' scripts
# Windows-only servers under Wine (the game-server:*-wine image). The prefix is
# $DATA_DIR/wine, made on first start. Scripts call wine_prepare <exe dir>
# from game_configure, then wine_exec <exe> <args...> from game_start.
APP_OS=windows
export WINEPREFIX="$DATA_DIR/wine" WINEDEBUG="${WINEDEBUG:--all}" WINEARCH=win64

wine_prepare() {
	local exe_dir="$1"
	if ! command -v wine >/dev/null; then
		echo "[game-server] $GAME is a Windows server: use the game-server:<version>-wine image" >&2
		return 1
	fi
	if [ ! -f "$WINEPREFIX/system.reg" ]; then
		echo "[game-server] Creating the Wine prefix"
		wineboot -i >/dev/null 2>&1
		wineserver -w
	fi
	# Steam's game server API loads steamclient64.dll from the exe's folder;
	# most servers don't ship it, so it comes from the Windows Steamworks redist.
	if [ ! -f "$exe_dir/steamclient64.dll" ]; then
		if [ ! -f "$DATA_DIR/steamworks-win/steamclient64.dll" ]; then
			echo "[game-server] Downloading the Steamworks SDK redist (Windows)"
			DepotDownloader -app 1007 -depot 1004 -os windows -osarch 64 -dir "$DATA_DIR/steamworks-win" |
				grep -vE '^ *[0-9.]+% |^Pre-allocating ' || true
		fi
		local f
		for f in steamclient64.dll tier0_s64.dll vstdlib_s64.dll; do
			[ -f "$DATA_DIR/steamworks-win/$f" ] && cp -f "$DATA_DIR/steamworks-win/$f" "$exe_dir/"
		done
	fi
}

# Wine makes windows even for headless servers (Unity's batch mode window,
# for one), so every server gets a virtual display.
wine_display() {
	rm -f /tmp/.X99-lock
	Xvfb :99 -screen 0 1024x768x24 -nolisten tcp >/dev/null 2>&1 &
	export DISPLAY=:99
}

wine_exec() {
	wine_display
	exec wine "$@"
}

# A graceful stop for servers without their own: SIGINT to the server alone
# (Wine turns it into a console Ctrl-C), not to Xvfb, which the entrypoint's
# stop would also hit and which takes the server down unsaved.
game_stop() {
	kill -INT "$1" 2>/dev/null || return 0
	for _ in $(seq 1 "${STOP_TIMEOUT:-60}"); do kill -0 "$1" 2>/dev/null || return 0; sleep 1; done
	return 1
}
