#!/bin/sh
# Build the NG+ ROM patch. Needs RGBDS (rgbasm, rgblink, rgbfix) on PATH or in $RGBDS,
# and the clean ROM: Mario Tennis (USA) CRC32 A781C63C.
# usage: ./build.sh "Mario Tennis (USA).gbc"
set -e
BASE="$1"; [ -f "$BASE" ] || { echo "usage: $0 base.gbc"; exit 1; }
R="${RGBDS:+$RGBDS/}"
VER=$(sed -n 's/^VERSION = "\(.*\)"/\1/p' tools/ngplus.py)
mkdir -p build
python3 -c "import zlib,sys; c=zlib.crc32(open(sys.argv[1],'rb').read()); sys.exit(0 if c==0xA781C63C else 'wrong base ROM (CRC32 %08X)'%c)" "$BASE"
python3 - <<'PY'
t=open('tools/templates/new_alex_main.bin','rb').read()
open('src/template_segs.bin','wb').write(t[0x084:0x0BB]+t[0x0BE:0x100]+t[0x180:0x300])
PY
${R}rgbasm -o build/ngplus.o src/ngplus.asm
${R}rgblink -O "$BASE" -o "build/Mario Tennis NG+ v$VER.gbc" -m build/ngplus.map build/ngplus.o
${R}rgbfix -v "build/Mario Tennis NG+ v$VER.gbc" 2>/dev/null
python3 tools/mkpatch.py "$BASE" "build/Mario Tennis NG+ v$VER.gbc" "build/Mario Tennis NG+ v$VER"
