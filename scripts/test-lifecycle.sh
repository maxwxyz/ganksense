#!/usr/bin/env bash
# Run after package.sh. Use the real ZIP and a disposable home. Never launch the downloaded app.
set -euo pipefail
cd "$(dirname "$0")/.."
root="$(mktemp -d)"
trap 'rm -rf -- "$root"' EXIT
export HOME="$root/Home" GANKSENSE_DIR="$root/My Apps" TMPDIR="$root/tmp" GANKSENSE_NO_OPEN=1
export FIXTURE="$root"
unset GANKSENSE_ZIP
mkdir -p "$HOME/Library" "$TMPDIR" "$root/bin" "$root/cache"
# macOS CI cross-compiles ARM64 on Intel. Simulate only the target architecture, network and
# user services. Use macOS's actual archive, plist and code-signature tools.
printf '#!/bin/sh\nif [ "$1" = -m ]; then echo arm64; else echo Darwin; fi\n' > "$root/bin/uname"
printf '#!/bin/sh\necho 26.0\n' > "$root/bin/sw_vers"
printf '#!/bin/sh\nexit 1\n' > "$root/bin/pgrep"
printf '#!/bin/sh\nexit 0\n' > "$root/bin/defaults"
printf '#!/bin/sh\nif [ "$1" = DARWIN_USER_CACHE_DIR ]; then echo "$FIXTURE/cache"; else echo "$TMPDIR"; fi\n' > "$root/bin/getconf"
cat > "$root/bin/curl" <<'STUB'
#!/usr/bin/env bash
set -eu
while [ "$1" != -o ]; do shift; done
case "$3" in
  'https://api.github.com/repos/maxwxyz/ganksense/releases?per_page=1')
    printf '[{"tag_name":"v0.2.1-preview.2"}]' > "$2" ;;
  https://github.com/maxwxyz/ganksense/releases/download/v0.2.1-preview.2/ganksense.zip*)
    cp "dist/$(basename "$3")" "$2" ;;
  *) exit 70 ;;
esac
STUB
chmod +x "$root/bin/"*
export PATH="$root/bin:$PATH"
id="io.github.maxwxyz.ganksense"
app="$GANKSENSE_DIR/GankSense Fork.app"
support="$HOME/Library/Application Support"
mkdir -p "$support/ganksense" "$support/$id" "$HOME/Library/Preferences/ByHost" "$HOME/Library/Caches/$id" "$HOME/Library/Saved Application State/$id.savedState"
touch "$support/ganksense/untouched" "$support/$id/records.json" "$HOME/Library/Preferences/$id.plist" "$HOME/Library/Preferences/ByHost/$id.test.plist"
mkdir -p "$GANKSENSE_DIR/ganksense.app" "$root/cache/$id" "$TMPDIR/$id-demo-00000000-0000-0000-0000-000000000001"
bash scripts/install.sh
[ -x "$app/Contents/MacOS/ganksense" ]
bash scripts/install.sh
[ -f "$support/$id/records.json" ]
cp dist/ganksense.zip "$root/bad.zip"
printf '%064d  bad.zip\n' 0 > "$root/bad.zip.sha256"
if GANKSENSE_ZIP="$root/bad.zip" bash scripts/install.sh; then exit 1; fi
[ -x "$app/Contents/MacOS/ganksense" ]
# Stub only the native login/notification helper in the temporary uninstaller copy.
sed 's|^    "$app/Contents/MacOS/ganksense" --prepare-uninstall .*|    touch "$FIXTURE/helper-called"|' scripts/uninstall.sh > "$root/remove.sh"
bash "$root/remove.sh"
[ -f "$root/helper-called" ] && [ ! -e "$app" ] && [ -f "$support/$id/records.json" ] || exit 1
GANKSENSE_ZIP="$PWD/dist/ganksense.zip" bash dist/install.sh
bash "$root/remove.sh" --purge
bash "$root/remove.sh" --purge
[ ! -e "$app" ]
[ -d "$GANKSENSE_DIR/ganksense.app" ]
[ -f "$support/ganksense/untouched" ]
[ -z "$(find "$HOME" "$root/cache" "$TMPDIR" -name "$id*" -print)" ]
ln -s "$GANKSENSE_DIR/ganksense.app" "$app"
if bash "$root/remove.sh" --purge; then exit 1; fi
[ -L "$app" ]
echo "Verified installation, update, checksum rejection, removal, purge and upstream isolation."
