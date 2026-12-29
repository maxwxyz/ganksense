#!/usr/bin/env bash
# Standalone macOS installer. Tagged release assets pin their own ZIP and digest.
set -euo pipefail

APP="ganksense.app"
BUNDLE_ID="app.ganksense.ganksense"
# Repository used by the standalone main-branch installer. Tagged scripts pin the URL below.
REPO="maxwxyz/ganksense"
RELEASE_URL=""
RELEASE_SHA256=""

fail() { printf 'Install stopped. %s\n' "$*" >&2; exit 1; }
download() { curl -fsSL --proto '=https' --proto-redir '=https' --retry 2 -o "$2" "$1"; }
is_ganksense() {
  [ -d "$1" ] && [ ! -L "$1" ] &&
    [ "$(plutil -extract CFBundleIdentifier raw -o - "$1/Contents/Info.plist")" = "$BUNDLE_ID" ]
}
running() { pgrep -u "$UID" -f '/ganksense\.app/Contents/MacOS/ganksense( |$)' >/dev/null; }
quit_app() {
  if running; then
    osascript -e "tell application id \"$BUNDLE_ID\" to quit" >/dev/null 2>&1 || true
    for _ in {1..20}; do running || return 0; sleep 0.3; done
    fail "Quit ganksense and run the installer again."
  fi
}

cleanup() {
  if [ -n "$tmp" ]; then rm -rf -- "$tmp"; fi
  if [ -n "$stage" ] && [ -d "$stage" ]; then
    if [ -d "$stage/previous" ] && [ ! -e "$dest" ]; then
      mv "$stage/previous" "$dest" || { printf 'Recover previous app from %s\n' "$stage" >&2; return 1; }
    fi
    rm -rf -- "$stage"
  fi
}

main() {
  [ "$#" = 0 ] || fail "No arguments are needed."
  [ "$(uname -s)" = Darwin ] || fail "macOS is required."
  [ "$(uname -m)" = arm64 ] || fail "Use an Apple Silicon Mac with a native Terminal."
  [ "$(sw_vers -productVersion | cut -d. -f1)" -ge 26 ] || fail "macOS 26 or newer is required."
  tmp=""
  stage=""
  dest=""
  trap cleanup EXIT
  tmp="$(mktemp -d "$TMPDIR/$BUNDLE_ID-install.XXXXXXXX")"
  local zip="$tmp/ganksense.zip" url="$RELEASE_URL" expected="$RELEASE_SHA256" tag dir
  if [ -n "$GANKSENSE_ZIP" ]; then
    cp "$GANKSENSE_ZIP" "$zip"
    if [ -z "$expected" ]; then expected="$(awk 'NR==1 {print $1}' "$GANKSENSE_ZIP.sha256")"; fi
  else
    if [ -z "$url" ]; then
      # /latest excludes previews. Read only the tag, then construct both URLs on our own repository.
      download "https://api.github.com/repos/$REPO/releases?per_page=1" "$tmp/releases.json"
      tag="$(plutil -extract 0.tag_name raw -o - "$tmp/releases.json")" || fail "No published release found."
      [[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+(-preview\.[0-9]+)?$ ]] || fail "Unexpected release tag."
      url="https://github.com/$REPO/releases/download/$tag/ganksense.zip"
      download "$url.sha256" "$tmp/checksum"
      expected="$(awk 'NR==1 {print $1}' "$tmp/checksum")"
    fi
    printf 'Downloading %s\n' "$url"
    download "$url" "$zip"
  fi
  [[ "$expected" =~ ^[0-9a-f]{64}$ ]] || fail "Missing or malformed checksum."
  [ "$(shasum -a 256 "$zip" | cut -d' ' -f1)" = "$expected" ] || fail "Checksum mismatch."
  ditto -x -k "$zip" "$tmp/out"
  is_ganksense "$tmp/out/$APP" || fail "Wrong application in archive."
  codesign --verify --deep --strict "$tmp/out/$APP" || fail "Invalid signature."

  dir="$GANKSENSE_DIR"
  if [ -z "$dir" ]; then
    if [ -e "$HOME/Applications/$APP" ] && [ -e "/Applications/$APP" ]; then
      fail "Two copies found. Set GANKSENSE_DIR to the Applications folder you want to update."
    fi
    if [ -e "$HOME/Applications/$APP" ]; then dir="$HOME/Applications"
    elif [ -e "/Applications/$APP" ] || [ -w /Applications ]; then dir="/Applications"
    else dir="$HOME/Applications"
    fi
  fi
  [[ "$dir" = /* && "$dir" != / ]] || fail "Use an absolute Applications directory."
  mkdir -p "$dir"
  dest="$dir/$APP"
  if [ -e "$dest" ] || [ -L "$dest" ]; then
    is_ganksense "$dest" || fail "Refusing to overwrite an unrelated app or symlink at $dest."
  fi
  stage="$(mktemp -d "$dir/.$BUNDLE_ID.XXXXXXXX")"
  ditto "$tmp/out/$APP" "$stage/new.app"
  codesign --verify --deep --strict "$stage/new.app"
  quit_app
  if [ -d "$dest" ]; then mv "$dest" "$stage/previous"; fi
  mv "$stage/new.app" "$dest"
  printf 'Installed %s\n' "$dest"
  if [ "$GANKSENSE_NO_OPEN" != 1 ]; then open "$dest"; fi
}

: "${TMPDIR:=/tmp}"
: "${GANKSENSE_ZIP:=}"
: "${GANKSENSE_DIR:=}"
: "${GANKSENSE_NO_OPEN:=0}"
main "$@"
