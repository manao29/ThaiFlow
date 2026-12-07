#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

APP_BUNDLE=".build-direct/ThaiFlow.app"
if [[ ! -d "$APP_BUNDLE" ]]; then
  echo "Error: $APP_BUNDLE not found. Run ./scripts/build.sh first." >&2
  exit 1
fi

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP_BUNDLE/Contents/Info.plist")"
VOL_NAME="ThaiFlow"
DIST_DIR="$ROOT_DIR/dist"
mkdir -p "$DIST_DIR"
DMG_OUT="$DIST_DIR/ThaiFlow-v${VERSION}-macOS.dmg"
ZIP_OUT="$DIST_DIR/ThaiFlow-v${VERSION}-macOS.zip"
RW_DMG="/tmp/thaiflow_rw_$$.dmg"
STAGE_DIR="/tmp/thaiflow_dmg_stage_$$"
BG_SWIFT="/tmp/thaiflow_render_dmg_bg_$$.swift"
BG_PNG="$STAGE_DIR/.background/dmg_bg.png"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

cleanup() {
  if [[ -d "/Volumes/$VOL_NAME" ]]; then
    hdiutil detach "/Volumes/$VOL_NAME" -quiet 2>/dev/null || hdiutil detach "/Volumes/$VOL_NAME" -force -quiet 2>/dev/null || true
  fi
  rm -rf "$STAGE_DIR" "$RW_DMG" "$BG_SWIFT"
}
trap cleanup EXIT

if [[ -d "/Volumes/$VOL_NAME" ]]; then
  hdiutil detach "/Volumes/$VOL_NAME" -quiet 2>/dev/null || hdiutil detach "/Volumes/$VOL_NAME" -force -quiet 2>/dev/null || true
fi

mkdir -p "$STAGE_DIR/.background"
ditto "$APP_BUNDLE" "$STAGE_DIR/ThaiFlow.app"

# Companion ZIP
rm -f "$ZIP_OUT"
ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$ZIP_OUT"

# Self-contained installer script inside the DMG
cat > "$STAGE_DIR/安装 ThaiFlow.command" <<'INSTALL_EOF'
#!/bin/zsh
set -eu

SRC_DIR="${0:A:h}"
SRC_APP="$SRC_DIR/ThaiFlow.app"
INPUT_DIR="$HOME/Library/Input Methods"
DEST_APP="$INPUT_DIR/ThaiFlow.app"

if [[ ! -d "$SRC_APP" ]]; then
  print "未找到 ThaiFlow.app，请在挂载的镜像中双击运行。"
  exit 1
fi

print "正在安装 ThaiFlow 到系统输入法目录..."
pkill -9 -f ThaiFlow 2>/dev/null || true
sleep 0.4

mkdir -p "$INPUT_DIR"
if [[ -d "$DEST_APP" ]]; then
  BACKUP_DIR="$HOME/Library/Application Support/ThaiFlow/Backups"
  mkdir -p "$BACKUP_DIR"
  ditto -c -k --norsrc --keepParent "$DEST_APP" "$BACKUP_DIR/ThaiFlow-$(date +%Y%m%d-%H%M%S).zip"
  rm -rf "$DEST_APP"
fi

ditto "$SRC_APP" "$DEST_APP"
xattr -cr "$DEST_APP" 2>/dev/null || true
codesign --force --sign - -r='designated => identifier "app.thaiflow.inputmethod.ThaiFlow"' "$DEST_APP" 2>/dev/null || true

LSREG="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
"$LSREG" -u "$SRC_APP" 2>/dev/null || true
"$LSREG" -f "$DEST_APP" 2>/dev/null || true

CACHE="$(getconf DARWIN_USER_CACHE_DIR 2>/dev/null || true)"
if [[ -n "$CACHE" ]]; then
  setopt NULL_GLOB
  rm -f "$CACHE"/com.apple.IntlDataCache.le* "$CACHE"/*/com.apple.IntlDataCache.le*
  rm -rf "$CACHE"/com.apple.Keyboard-Settings.extension
  unsetopt NULL_GLOB
fi

killall -9 "System Settings" com.apple.Keyboard-Settings.extension 2>/dev/null || true
killall TextInputMenuAgent TextInputSwitcher CursorUIViewService cfprefsd 2>/dev/null || true
sleep 0.6

"$DEST_APP/Contents/MacOS/ThaiFlow" --repair-input-sources 2>/dev/null || true
killall TextInputMenuAgent TextInputSwitcher CursorUIViewService 2>/dev/null || true
sleep 0.4

open "$DEST_APP" --args --preferences
print "ThaiFlow 安装完成，请在右上角输入法菜单中选用 ThaiFlow。"
INSTALL_EOF
chmod +x "$STAGE_DIR/安装 ThaiFlow.command"

# Render crisp Retina (1280x736 @2x for 640x368pt Finder content area) Snippy-styled backdrop
cat > "$BG_SWIFT" <<'SWIFT_EOF'
import AppKit
import CoreGraphics
import Foundation

let args = CommandLine.arguments
let outPath = args[1]
let version = args[2]

let ptW: CGFloat = 640
let ptH: CGFloat = 368
let scale: CGFloat = 2.0
let pxW = Int(ptW * scale)
let pxH = Int(ptH * scale)

let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(
    data: nil,
    width: pxW,
    height: pxH,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
)!

ctx.setAllowsAntialiasing(true)
ctx.setShouldAntialias(true)
ctx.interpolationQuality = .high
ctx.scaleBy(x: scale, y: scale)
ctx.translateBy(x: 0, y: ptH)
ctx.scaleBy(x: 1, y: -1)

// 1. Architectural porcelain-to-ice-blue gradient
let bgGrad = CGGradient(
    colorsSpace: colorSpace,
    colors: [
        CGColor(red: 252/255, green: 253/255, blue: 255/255, alpha: 1.0),
        CGColor(red: 245/255, green: 248/255, blue: 253/255, alpha: 1.0),
        CGColor(red: 237/255, green: 243/255, blue: 252/255, alpha: 1.0)
    ] as CFArray,
    locations: [0.0, 0.55, 1.0]
)!
ctx.drawLinearGradient(bgGrad, start: CGPoint(x: ptW * 0.5, y: 0), end: CGPoint(x: ptW * 0.5, y: ptH), options: [])

// 2. Subtle precision dot matrix
ctx.setFillColor(red: 37/255, green: 76/255, blue: 158/255, alpha: 0.042)
var gy: CGFloat = 20
while gy < ptH - 14 {
    var gx: CGFloat = 20
    while gx < ptW - 14 {
        ctx.fillEllipse(in: CGRect(x: gx - 0.7, y: gy - 0.7, width: 1.4, height: 1.4))
        gx += 20
    }
    gy += 20
}

// 3. Soft radial ambient blooms behind left & right stages
let leftX: CGFloat = 178
let rightX: CGFloat = 462
let cardTopY: CGFloat = 128
let cardW: CGFloat = 160
let cardH: CGFloat = 158
let cardMidY: CGFloat = cardTopY + cardH * 0.5

for (cx, alpha) in [(leftX, 0.12), (rightX, 0.09)] {
    let aura = CGGradient(
        colorsSpace: colorSpace,
        colors: [
            CGColor(red: 37/255, green: 99/255, blue: 235/255, alpha: alpha),
            CGColor(red: 37/255, green: 99/255, blue: 235/255, alpha: 0.0)
        ] as CFArray,
        locations: [0.0, 1.0]
    )!
    ctx.drawRadialGradient(
        aura,
        startCenter: CGPoint(x: cx, y: cardMidY),
        startRadius: 0,
        endCenter: CGPoint(x: cx, y: cardMidY),
        endRadius: 160,
        options: [.drawsBeforeStartLocation]
    )
}

// 4. Proportioned stage cards
let leftCard = CGRect(x: leftX - cardW * 0.5, y: cardTopY, width: cardW, height: cardH)
let rightCard = CGRect(x: rightX - cardW * 0.5, y: cardTopY, width: cardW, height: cardH)

let leftPath = CGPath(roundedRect: leftCard, cornerWidth: 24, cornerHeight: 24, transform: nil)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: 8), blur: 20, color: CGColor(red: 24/255, green: 56/255, blue: 132/255, alpha: 0.08))
ctx.addPath(leftPath)
ctx.setFillColor(red: 1, green: 1, blue: 1, alpha: 0.92)
ctx.fillPath()
ctx.restoreGState()
ctx.addPath(leftPath)
ctx.setStrokeColor(red: 204/255, green: 216/255, blue: 238/255, alpha: 0.85)
ctx.setLineWidth(1.0)
ctx.strokePath()

let rightPath = CGPath(roundedRect: rightCard, cornerWidth: 24, cornerHeight: 24, transform: nil)
ctx.saveGState()
ctx.addPath(rightPath)
ctx.setFillColor(red: 37/255, green: 99/255, blue: 235/255, alpha: 0.05)
ctx.fillPath()
ctx.addPath(rightPath)
ctx.setStrokeColor(red: 37/255, green: 99/255, blue: 235/255, alpha: 0.42)
ctx.setLineWidth(1.4)
ctx.strokePath()
ctx.restoreGState()

// 5. Directional connector cue (app -> installer)
let arrowY: CGFloat = 196
let dashStartX: CGFloat = 276
let dashEndX: CGFloat = 358
let tipX: CGFloat = 372

ctx.saveGState()
ctx.move(to: CGPoint(x: dashStartX, y: arrowY))
ctx.addLine(to: CGPoint(x: dashEndX, y: arrowY))
ctx.setStrokeColor(red: 37/255, green: 99/255, blue: 235/255, alpha: 0.85)
ctx.setLineWidth(2.4)
ctx.setLineCap(.round)
ctx.setLineDash(phase: 0, lengths: [6.5, 5.5])
ctx.strokePath()

let arrowHead = CGMutablePath()
arrowHead.move(to: CGPoint(x: tipX, y: arrowY))
arrowHead.addLine(to: CGPoint(x: tipX - 13, y: arrowY - 8))
arrowHead.addLine(to: CGPoint(x: tipX - 9.5, y: arrowY))
arrowHead.addLine(to: CGPoint(x: tipX - 13, y: arrowY + 8))
arrowHead.closeSubpath()
ctx.addPath(arrowHead)
ctx.setFillColor(red: 37/255, green: 99/255, blue: 235/255, alpha: 0.92)
ctx.fillPath()
ctx.restoreGState()

// 6. Typography
let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: true)
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = nsCtx

let titleAttr: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 21, weight: .bold),
    .foregroundColor: NSColor(calibratedRed: 20/255, green: 24/255, blue: 33/255, alpha: 1.0)
]
let titleStr = NSAttributedString(string: "ThaiFlow", attributes: titleAttr)
let titleSize = titleStr.size()

let verAttr: [NSAttributedString.Key: Any] = [
    .font: NSFont.monospacedSystemFont(ofSize: 11, weight: .semibold),
    .foregroundColor: NSColor(calibratedRed: 37/255, green: 99/255, blue: 235/255, alpha: 1.0)
]
let verStr = NSAttributedString(string: "v\(version)", attributes: verAttr)
let verSize = verStr.size()
let verPillW = verSize.width + 15
let verPillH: CGFloat = 19

let headerTotalW = titleSize.width + 8 + verPillW
let headerStartX = (ptW - headerTotalW) * 0.5
let headerTopY: CGFloat = 38

titleStr.draw(at: CGPoint(x: headerStartX, y: headerTopY))

let verPillRect = CGRect(
    x: headerStartX + titleSize.width + 8,
    y: headerTopY + (titleSize.height - verPillH) * 0.5 + 0.5,
    width: verPillW,
    height: verPillH
)
let verPillPath = NSBezierPath(roundedRect: verPillRect, xRadius: verPillH * 0.5, yRadius: verPillH * 0.5)
NSColor(calibratedRed: 37/255, green: 99/255, blue: 235/255, alpha: 0.10).setFill()
verPillPath.fill()
NSColor(calibratedRed: 37/255, green: 99/255, blue: 235/255, alpha: 0.28).setStroke()
verPillPath.lineWidth = 0.8
verPillPath.stroke()
verStr.draw(at: CGPoint(x: verPillRect.minX + 7.5, y: verPillRect.minY + (verPillH - verSize.height) * 0.5 - 0.5))

let subAttr: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 13, weight: .medium),
    .foregroundColor: NSColor(calibratedRed: 88/255, green: 98/255, blue: 116/255, alpha: 1.0)
]
let subStr = NSAttributedString(string: "双击右侧「安装 ThaiFlow.command」即可自动部署到系统输入法", attributes: subAttr)
let subSize = subStr.size()
subStr.draw(at: CGPoint(x: (ptW - subSize.width) * 0.5, y: 71))

let hintAttr: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 10.5, weight: .semibold),
    .foregroundColor: NSColor(calibratedRed: 37/255, green: 99/255, blue: 235/255, alpha: 0.84)
]
let hintStr = NSAttributedString(string: "一键安装", attributes: hintAttr)
let hintSize = hintStr.size()
hintStr.draw(at: CGPoint(x: (ptW - hintSize.width) * 0.5 - 1, y: arrowY - 25))

NSGraphicsContext.restoreGraphicsState()

let cgImg = ctx.makeImage()!
let rep = NSBitmapImageRep(cgImage: cgImg)
rep.size = NSSize(width: ptW, height: ptH)
let pngData = rep.representation(using: .png, properties: [:])!
try pngData.write(to: URL(fileURLWithPath: outPath))
print("Rendered DMG background: \(outPath)")
SWIFT_EOF

swift "$BG_SWIFT" "$BG_PNG" "$VERSION"

if [[ -f "Resources/AppIcon.icns" ]]; then
  cp "Resources/AppIcon.icns" "$STAGE_DIR/.VolumeIcon.icns"
fi

rm -f "$RW_DMG" "$DMG_OUT"
STAGE_MB="$(du -sm "$STAGE_DIR" | awk '{print $1}')"
RW_SIZE_MB=$((STAGE_MB + 32))
hdiutil create -volname "$VOL_NAME" -srcfolder "$STAGE_DIR" -fs HFS+ -format UDRW -size "${RW_SIZE_MB}m" "$RW_DMG" >/dev/null

hdiutil attach "$RW_DMG" -mountpoint "/Volumes/$VOL_NAME" -readwrite -noverify -noautoopen >/dev/null

chflags hidden "/Volumes/$VOL_NAME/.background" 2>/dev/null || true
if [[ -f "/Volumes/$VOL_NAME/.VolumeIcon.icns" ]]; then
  chflags hidden "/Volumes/$VOL_NAME/.VolumeIcon.icns" 2>/dev/null || true
  if command -v SetFile >/dev/null 2>&1; then
    SetFile -a V "/Volumes/$VOL_NAME/.VolumeIcon.icns" || true
    SetFile -a C "/Volumes/$VOL_NAME" || true
  fi
fi
if command -v SetFile >/dev/null 2>&1; then
  SetFile -a V "/Volumes/$VOL_NAME/.background" || true
fi

osascript <<APPLESCRIPT_EOF
tell application "Finder"
    tell disk "$VOL_NAME"
        open
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        set the bounds of container window to {240, 160, 880, 566}
        set viewOptions to the icon view options of container window
        set arrangement of viewOptions to not arranged
        set icon size of viewOptions to 88
        set text size of viewOptions to 13
        set background picture of viewOptions to file ".background:dmg_bg.png"
        set position of item "ThaiFlow.app" of container window to {178, 196}
        set position of item "安装 ThaiFlow.command" of container window to {462, 196}
        update without registering applications
        delay 1.5
        close
    end tell
end tell
APPLESCRIPT_EOF

sync
sleep 1

python3 - "/Volumes/$VOL_NAME/.DS_Store" <<'PY_EOF'
import plistlib
import struct
import sys

ds_path = sys.argv[1]
data = bytearray(open(ds_path, "rb").read())

ver, magic, root_off, root_size, root_off2 = struct.unpack(">I4sIII", data[:20])
assert magic == b"Bud1", f"Unexpected .DS_Store magic: {magic!r}"

toc = data[4 + root_off : 4 + root_off + root_size]
num_blocks, _ = struct.unpack(">II", toc[:8])
addrs = [struct.unpack(">I", toc[8 + i * 4 : 12 + i * 4])[0] for i in range(num_blocks)]

dsdb_off = 4 + (addrs[1] & ~0x1F)
root_node, height, nrec, nnodes, page_sz = struct.unpack(">IIIII", data[dsdb_off : dsdb_off + 20])
assert height == 0 and nnodes == 1, f"Expected single-leaf B-tree, got height={height}, nnodes={nnodes}"

leaf_addr = addrs[root_node]
leaf_off = 4 + (leaf_addr & ~0x1F)
leaf_cap = 1 << (leaf_addr & 0x1F)
leaf = bytes(data[leaf_off : leaf_off + leaf_cap])

pmode, rcnt = struct.unpack(">II", leaf[:8])
assert pmode == 0

records = {}
lp = 8
for _ in range(rcnt):
    flen = struct.unpack(">I", leaf[lp : lp + 4])[0]
    lp += 4
    fn = leaf[lp : lp + flen * 2].decode("utf-16-be")
    lp += flen * 2
    code = leaf[lp : lp + 4].decode("latin1")
    lp += 4
    dt = leaf[lp : lp + 4].decode("latin1")
    lp += 4
    if dt == "blob":
        bl = struct.unpack(">I", leaf[lp : lp + 4])[0]
        raw_val = leaf[lp : lp + 4 + bl]
        lp += 4 + bl
    elif dt in ("long", "shor", "type"):
        raw_val = leaf[lp : lp + 4]
        lp += 4
    elif dt == "bool":
        raw_val = leaf[lp : lp + 1]
        lp += 1
    elif dt in ("comp", "dutc"):
        raw_val = leaf[lp : lp + 8]
        lp += 8
    elif dt == "ustr":
        ul = struct.unpack(">I", leaf[lp : lp + 4])[0]
        raw_val = leaf[lp : lp + 4 + ul * 2]
        lp += 4 + ul * 2
    else:
        raise ValueError(f"Unsupported .DS_Store field type: {dt}")
    records[(fn, code)] = (dt, raw_val)

bwsp_dict = {
    "ContainerShowSidebar": False,
    "ShowPathbar": False,
    "ShowPreviewPane": False,
    "ShowSidebar": False,
    "ShowStatusBar": False,
    "ShowTabView": False,
    "ShowToolbar": False,
    "WindowBounds": "{{240, 220}, {640, 404}}",
}
bwsp_bytes = plistlib.dumps(bwsp_dict, fmt=plistlib.FMT_BINARY)
records[(".", "bwsp")] = ("blob", struct.pack(">I", len(bwsp_bytes)) + bwsp_bytes)

assert (".", "icvp") in records, "Missing icvp record from Finder"
icvp_dict = plistlib.loads(records[(".", "icvp")][1][4:])
assert "backgroundImageAlias" in icvp_dict, "Missing backgroundImageAlias in icvp"
icvp_dict.update({
    "arrangeBy": "none",
    "backgroundColorRed": 1.0,
    "backgroundColorGreen": 1.0,
    "backgroundColorBlue": 1.0,
    "backgroundType": 2,
    "gridOffsetX": 0.0,
    "gridOffsetY": 0.0,
    "gridSpacing": 100.0,
    "iconSize": 88.0,
    "labelOnBottom": True,
    "showIconPreview": True,
    "showItemInfo": False,
    "textSize": 13.0,
    "viewOptionsVersion": 1,
})
icvp_bytes = plistlib.dumps(icvp_dict, fmt=plistlib.FMT_BINARY)
records[(".", "icvp")] = ("blob", struct.pack(">I", len(icvp_bytes)) + icvp_bytes)

records[(".", "vstl")] = ("type", b"icnv")
records[(".", "vSrn")] = ("long", struct.pack(">I", 1))

def make_iloc(x: int, y: int) -> bytes:
    payload = struct.pack(">IIII", x, y, 0xFFFFFFFF, 0xFFFF0000)
    return struct.pack(">I", len(payload)) + payload

records[("ThaiFlow.app", "Iloc")] = ("blob", make_iloc(178, 196))
records[("安装 ThaiFlow.command", "Iloc")] = ("blob", make_iloc(462, 196))
records[(".background", "Iloc")] = ("blob", make_iloc(178, 560))
records[(".VolumeIcon.icns", "Iloc")] = ("blob", make_iloc(320, 560))
records[(".fseventsd", "Iloc")] = ("blob", make_iloc(462, 560))

sorted_items = sorted(records.items(), key=lambda kv: (kv[0][0].lower().encode("utf-16-be"), kv[0][1].encode("latin1")))

out_leaf = bytearray(struct.pack(">II", 0, len(sorted_items)))
for (fn, code), (dt, raw_val) in sorted_items:
    fn_u16 = fn.encode("utf-16-be")
    out_leaf += struct.pack(">I", len(fn))
    out_leaf += fn_u16
    out_leaf += code.encode("latin1")
    out_leaf += dt.encode("latin1")
    out_leaf += raw_val

assert len(out_leaf) <= leaf_cap
out_leaf += b"\x00" * (leaf_cap - len(out_leaf))

data[leaf_off : leaf_off + leaf_cap] = out_leaf
data[dsdb_off : dsdb_off + 20] = struct.pack(">IIIII", root_node, height, len(sorted_items), nnodes, page_sz)

with open(ds_path, "wb") as f:
    f.write(data)
PY_EOF

rm -rf "/Volumes/$VOL_NAME/.fseventsd" "/Volumes/$VOL_NAME/.Trashes" 2>/dev/null || true

if [[ -x "$LSREGISTER" ]]; then
  "$LSREGISTER" -u "/Volumes/$VOL_NAME/ThaiFlow.app" >/dev/null 2>&1 || true
fi

sync
sleep 1
hdiutil detach "/Volumes/$VOL_NAME" -quiet || hdiutil detach "/Volumes/$VOL_NAME" -force -quiet

hdiutil convert "$RW_DMG" -format UDZO -imagekey zlib-level=9 -o "$DMG_OUT" >/dev/null

echo "Built DMG & ZIP installers:"
ls -lh "$DMG_OUT" "$ZIP_OUT"
