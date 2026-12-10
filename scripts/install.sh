#!/usr/bin/env bash
# Install / reinstall Bartender4 from this checkout into the WoW Forever client.
#
# Usage:
#   scripts/install.sh              # copy the working tree into AddOns/Bartender4
#   scripts/install.sh --host arch  # the same on another machine over SSH
#
# Uncommitted changes are included. The TOC's @project-version@ becomes the
# checkout's `git describe`, so /bt shows which build runs.
#
# The libraries listed as externals in .pkgmeta are not in the repo. The
# install keeps the ones already in AddOns/Bartender4/libs, so install a
# packaged release (CurseForge) once before the first run.
#
# --host takes an SSH destination (a host alias from your SSH config, or
# user@host) with key-based login; WOW_DIR is then a path on that machine.
#
# Environment overrides:
#   WOW_DIR     WoW client dir (default: Forever under Faugus/battlenet)

set -euo pipefail

ADDON="Bartender4"
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WOW_DIR="${WOW_DIR:-/mnt/data02/Games/Faugus/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_}"
TARGET="$WOW_DIR/Interface/AddOns/$ADDON"

die() { echo "error: $*" >&2; exit 1; }

HOST=""

# Runs a command here, or on $HOST over SSH with its arguments quoted.
on_target() {
	if [[ -n "$HOST" ]]; then
		ssh -o BatchMode=yes "$HOST" "$(printf '%q ' "$@")"
	else
		"$@"
	fi
}

where() {
	if [[ -n "$HOST" ]]; then echo "$HOST:$1"; else echo "$1"; fi
}

while [[ $# -gt 0 ]]; do
	case "$1" in
		--host)
			[[ -n "${2:-}" && "$2" != -* ]] || die "--host needs an SSH destination, e.g. --host arch"
			HOST="$2"; shift 2 ;;
		-h|--help) sed -n '2,19p' "$0"; exit 0 ;;
		*) die "unknown argument: $1 (see --help)" ;;
	esac
done

if [[ -n "$HOST" ]]; then
	on_target true || die "cannot reach $HOST over SSH (key-based login is required)"
fi
on_target test -f "$TARGET/libs/LibStub/LibStub.lua" \
	|| die "no libs in $(where "$TARGET"); install a packaged $ADDON release there once first"
[[ ! -L "$TARGET" ]] || die "$(where "$TARGET") is a symlink; remove it first if you want a copy"

stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT

# What the packager leaves out (.pkgmeta ignore), plus dotfiles and dev scripts.
rsync -a \
	--exclude='.*' \
	--exclude='/scripts/' \
	--exclude='/locale/find-locale-strings.lua' \
	--exclude='/locale/wowace-locale-import.sh' \
	"$REPO_DIR/" "$stage/$ADDON/"

# The game runs Lua 5.1; newer luac rejects some valid 5.1 code.
luac_bin="$(command -v luac5.1 || command -v luac)" || die "no luac found"
while IFS= read -r -d '' file; do
	"$luac_bin" -p "$file" || die "syntax error in ${file#"$stage/$ADDON/"}; not installing"
done < <(find "$stage/$ADDON" -name '*.lua' -print0)

version="$(git -C "$REPO_DIR" describe --always --dirty --tags 2>/dev/null || echo dev)"
sed -i "s/@project-version@/$version/" "$stage/$ADDON/$ADDON.toc"

# --delete removes files dropped from the repo; P keeps the installed externals in libs/.
rsync_args=(-a --delete --filter='P /libs/*' "$stage/$ADDON/")
if [[ -n "$HOST" ]]; then
	# -s keeps the spaces and parentheses in the client path away from the remote shell.
	rsync "${rsync_args[@]}" -s -e "ssh -o BatchMode=yes" "$HOST:$TARGET/"
else
	rsync "${rsync_args[@]}" "$TARGET/"
fi

echo "installed $ADDON $version -> $(where "$TARGET")"
echo "done. In game: /reload (restart the client if you added new files to a .toc)"
