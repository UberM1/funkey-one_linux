#!/usr/bin/env bash
set -euo pipefail

libexec=@libexec@
game_zip_page="https://www.mediafire.com/file/s51yymn2ud1wiqf/U.B._Funkeys_5.0_Full_Game.zip/file"
installer_url="https://www.funkeyone.com/downloads/UBFunkeys-Setup-x64.exe"
flash_clsid='{D27CDB6E-AE6D-11cf-96B8-444553540000}'

data_dir="${XDG_DATA_HOME:-$HOME/.local/share}/funkeyone"
cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/funkeyone"
applied_build_file="$data_dir/applied-build"

export WINEPREFIX="${WINEPREFIX:-$data_dir/prefix}"
export FUNKEY_HOME="${FUNKEY_HOME:-$(xdg-user-dir DOCUMENTS)/U.B. Funkeys}"
export FUNKEY_BRIDGE_DIR="$libexec"

say() { printf '\n==> %s\n' "$*"; }
die() {
	printf 'error: %s\n' "$*" >&2
	exit 1
}

download() {
	local url="$1" destination="$2"
	curl -fL --retry 3 -C - -A 'Mozilla/5.0' -o "$destination.part" "$url"
	mv "$destination.part" "$destination"
}

resolve_game_zip_url() {
	local page links
	page="$(curl -fsSL -A 'Mozilla/5.0' "$game_zip_page")"
	links="$(grep -oiE "https?://download[^\"'[:space:]<>]+" <<<"$page")" ||
		die "no download link found at $game_zip_page; fetch the zip by hand and set FUNKEY_LOCAL_ZIP"
	printf '%s\n' "${links%%$'\n'*}"
}

ensure_dotnet() {
	# mscoree and mshtml are disabled so prefix creation skips the Mono and Gecko prompts
	[ -f "$WINEPREFIX/system.reg" ] || WINEDLLOVERRIDES='mscoree,mshtml=' wineboot --init
	if wine reg query 'HKLM\Software\Microsoft\NET Framework Setup\NDP\v4\Full' /v Version >/dev/null 2>&1; then
		return
	fi
	say "Installing .NET 4.8 into $WINEPREFIX (takes several minutes)"
	winetricks -q dotnet48
}

ensure_game_assets() {
	if [ -d "$FUNKEY_HOME/RadicaGame" ]; then
		return
	fi
	local zip="${FUNKEY_LOCAL_ZIP:-$cache_dir/game.zip}"
	if [ -z "${FUNKEY_LOCAL_ZIP:-}" ] && [ ! -f "$zip" ]; then
		say "Downloading the game assets (~900 MB)"
		download "$(resolve_game_zip_url)" "$zip"
	fi
	say "Extracting the game assets into $FUNKEY_HOME"
	local staging radica
	staging="$(mktemp -d -p "$cache_dir")"
	unzip -q "$zip" -d "$staging"
	radica="$(find "$staging" -maxdepth 4 -type d -iname RadicaGame -print -quit)"
	[ -n "$radica" ] || die "expected a RadicaGame directory inside $zip, found none"
	mkdir -p "$FUNKEY_HOME"
	cp -a "$(dirname "$radica")/." "$FUNKEY_HOME/"
	rm -rf "$staging"
	[ -n "${FUNKEY_LOCAL_ZIP:-}" ] || rm -f "$zip"
}

ensure_client() {
	if [ -f "$FUNKEY_HOME/RadicaGame/FunkeyOne.exe" ] && [ -f "$FUNKEY_HOME/MegaByte/MegaByte.exe" ]; then
		return
	fi
	local installer="${FUNKEY_LOCAL_INSTALLER:-$cache_dir/UBFunkeys-Setup-x64.exe}"
	if [ -z "${FUNKEY_LOCAL_INSTALLER:-}" ] && [ ! -f "$installer" ]; then
		say "Downloading the FunkeyOne installer"
		download "$installer_url" "$installer"
	fi
	say "Extracting the FunkeyOne client from $installer"
	rm -rf "$FUNKEY_HOME/MegaByte"
	python3 "$libexec/extract-payload.py" "$installer" "$FUNKEY_HOME/RadicaGame" "$FUNKEY_HOME/MegaByte"
	# with these values gone the in-game patcher leaves the extracted client alone
	local value
	for value in GamePatchVersion PendingUpdateXml TrunkVersion; do
		wine reg delete 'HKCU\Software\OpenFK\FunkeyOne' /v "$value" /f >/dev/null 2>&1 || true
	done
}

apply_shims() {
	local radica="$FUNKEY_HOME/RadicaGame" megabyte="$FUNKEY_HOME/MegaByte"
	[ -f "$radica/FlashReal.ocx" ] || mv "$radica/Flash.ocx" "$radica/FlashReal.ocx"
	install -m644 "$libexec/flashshim.dll" "$radica/Flash.ocx"
	install -m644 "$libexec/ninput.dll" "$radica/ninput.dll"
	install -m644 "$libexec/libusb-1.0.dll" "$megabyte/libusb-1.0.dll"

	local flash_real megabyte_version
	flash_real="$(wine winepath -w "$radica/FlashReal.ocx" | tr -d '\r')"
	wine reg add "HKCR\\CLSID\\$flash_clsid\\InprocServer32" /ve /d "$flash_real" /f >/dev/null

	# a MegaByteVersion older than the server's makes the game run the libusbK driver installer, which crashes under Wine
	megabyte_version="$(strings "$megabyte/MegaByte.exe" | grep -E '^[0-9]+(\.[0-9]+){3}$' | tail -n1)" ||
		die "expected a four-part version string in $megabyte/MegaByte.exe, found none"
	wine reg add 'HKCU\Software\OpenFK\FunkeyOne' /v MegaByteVersion /t REG_SZ /d "$megabyte_version" /f >/dev/null
}

if [ ! -f "$applied_build_file" ] || [ "$(<"$applied_build_file")" != "$libexec" ]; then
	mkdir -p "$data_dir" "$cache_dir"
	ensure_dotnet
	ensure_game_assets
	ensure_client
	apply_shims
	printf '%s\n' "$libexec" >"$applied_build_file"
fi

exec "$libexec/funkeyone.sh" "$@"
