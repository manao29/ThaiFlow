#!/bin/zsh
set -eu
cd "${0:A:h}/.."
source_app="$PWD/.build-direct/ThaiFlow.app"
input_dir="$HOME/Library/Input Methods"
installed_app="$input_dir/ThaiFlow.app"

if [[ ! -d "$source_app" ]]; then
  print '请先运行 scripts/build.sh。'
  exit 1
fi

pkill -9 -f ThaiFlow 2>/dev/null || true
sleep 0.4

mkdir -p "$input_dir"
if [[ -d "$installed_app" ]]; then
  backup_dir="$HOME/Library/Application Support/ThaiFlow/Backups"
  mkdir -p "$backup_dir"
  ditto -c -k --norsrc --keepParent "$installed_app" "$backup_dir/ThaiFlow-$(date +%Y%m%d-%H%M%S).zip"
  ls -t "$backup_dir"/ThaiFlow-*.zip 2>/dev/null | tail -n +6 | xargs -I {} rm -f "{}" 2>/dev/null || true
  rm -rf "$installed_app"
fi

ditto "$source_app" "$installed_app"
codesign --force --sign - -r='designated => identifier "app.thaiflow.inputmethod.ThaiFlow"' --entitlements Resources/ThaiFlow.entitlements "$installed_app"
codesign --verify --deep --strict "$installed_app"

LSREG="/System/Library/Frameworks/CoreServices.framework/Versions/A/Frameworks/LaunchServices.framework/Versions/A/Support/lsregister"
"$LSREG" -u "$source_app" 2>/dev/null || true
"$LSREG" -u "$installed_app" 2>/dev/null || true
"$LSREG" -dump 2>/dev/null | grep -E '^path:.*ThaiFlow\.app' | sed -E 's/^path:[[:space:]]+(.*)[[:space:]]+\(0x[0-9a-f]+\)$/\1/' | sort -u | while IFS= read -r p; do
  [[ -z "$p" ]] && continue
  "$LSREG" -u "$p" 2>/dev/null || true
done

# Preserve existing user preferences across upgrades

# Close System Settings if open so it does not lock old extension caches
killall -9 "System Settings" com.apple.Keyboard-Settings.extension 2>/dev/null || true
sleep 0.3

python3 - <<'PY'
import plistlib, subprocess, os, tempfile

def load(domain):
    try:
        data = subprocess.check_output(["defaults", "export", domain, "-"], stderr=subprocess.DEVNULL)
        return plistlib.loads(data)
    except Exception:
        return None

def dump(domain, pl):
    fd, path = tempfile.mkstemp(suffix=".plist")
    os.close(fd)
    with open(path, "wb") as f:
        plistlib.dump(pl, f)
    subprocess.check_call(["defaults", "import", domain, path])
    os.remove(path)

def is_thaiflow(item):
    if not isinstance(item, dict):
        return False
    bundle = str(item.get("Bundle ID", "")).lower()
    mode = str(item.get("Input Mode", "")).lower()
    return "thaiflow" in bundle or "thaiflow" in mode

mode_entry = {
    "Bundle ID": "app.thaiflow.inputmethod.ThaiFlow",
    "Input Mode": "app.thaiflow.inputmethod.ThaiFlow.th",
    "InputSourceKind": "Input Mode",
}
parent_entry = {
    "Bundle ID": "app.thaiflow.inputmethod.ThaiFlow",
    "InputSourceKind": "Keyboard Input Method",
}

# 1. Update com.apple.HIToolbox
# IMPORTANT: Third-party input sources belong in com.apple.inputsources, NOT com.apple.HIToolbox's AppleEnabledInputSources!
hitoolbox = load("com.apple.HIToolbox")
if hitoolbox:
    changed = False
    for key in ("AppleEnabledInputSources", "AppleInputSourceHistory"):
        items = hitoolbox.get(key)
        if isinstance(items, list):
            kept = [x for x in items if not is_thaiflow(x)]
            if key != "AppleEnabledInputSources":
                kept.append(mode_entry)
            if kept != items:
                hitoolbox[key] = kept
                changed = True
    
    selected = hitoolbox.get("AppleSelectedInputSources")
    if isinstance(selected, list):
        was = any(is_thaiflow(x) for x in selected)
        kept = [x for x in selected if not is_thaiflow(x)]
        if was:
            kept.append(mode_entry)
        if kept != selected:
            hitoolbox["AppleSelectedInputSources"] = kept
            changed = True
    if changed:
        dump("com.apple.HIToolbox", hitoolbox)

# 2. Update com.apple.inputsources
inputsources = load("com.apple.inputsources")
if inputsources:
    changed = False
    key = "AppleEnabledThirdPartyInputSources"
    items = inputsources.get(key)
    if isinstance(items, list):
        kept = [x for x in items if not is_thaiflow(x)]
        kept.append(parent_entry)
        kept.append(mode_entry)
        if kept != items:
            inputsources[key] = kept
            changed = True
    if changed:
        dump("com.apple.inputsources", inputsources)
PY

# Comprehensive cache cleaning for macOS keyboard & input sources
CACHE="$(getconf DARWIN_USER_CACHE_DIR 2>/dev/null || true)"
if [[ -n "$CACHE" ]]; then
  setopt NULL_GLOB
  rm -f "$CACHE"/com.apple.IntlDataCache.le*
  rm -f "$CACHE"/*/com.apple.IntlDataCache.le*
  rm -f "$CACHE"/com.apple.Keyboard-Settings.extension/com.apple.IntlDataCache.le*
  rm -f "$CACHE"/com.apple.SSMenuAgent/com.apple.IntlDataCache.le*
  rm -rf "$CACHE"/com.apple.Keyboard-Settings.extension
  unsetopt NULL_GLOB
fi

killall -9 "System Settings" com.apple.Keyboard-Settings.extension 2>/dev/null || true
killall TextInputMenuAgent TextInputSwitcher CursorUIViewService cfprefsd 2>/dev/null || true
sleep 0.7

"$LSREG" -f "$installed_app" 2>/dev/null || true
"$installed_app/Contents/MacOS/ThaiFlow" --repair-input-sources 2>/dev/null || true
killall TextInputMenuAgent TextInputSwitcher CursorUIViewService 2>/dev/null || true
sleep 0.5

open -g -j "$installed_app"

print "=========================================="
print "ThaiFlow 已成功安装到系统输入法目录："
print "$installed_app"
print "已清理重复输入源，菜单中应只保留一项 ThaiFlow。"
print "=========================================="
