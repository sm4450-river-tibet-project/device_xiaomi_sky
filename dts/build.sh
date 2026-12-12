#!/bin/bash
# Build sky.dtb and dtbo.img from source.
#
# Sources live in this directory. The SoC/board and techpack inputs are the
# repos the ROM already syncs; point K/D/T at them (defaults match this
# checkout). Everything here is regenerated - nothing is hand-edited in
# prebuilt/ any more.
#
#   K  kernel tree            (include/dt-bindings, camera headers)
#   D  device devicetrees     (ravelin.dtsi, ravelin-sde.dtsi, ...)
#   T  techpack DT            (display, camera, audio, video)
#   O  scratch dir for preprocessed output
#
# Usage:  bash dts/build.sh
set -e

HERE="$(cd "$(dirname "$0")" && pwd)"
# gcc/dtc are native binaries: they cannot open MSYS /d/... paths.
if command -v cygpath >/dev/null 2>&1; then HERE="$(cygpath -m "$HERE")"; fi
ROOT="$(dirname "$HERE")"

# Repo layout: device/xiaomi/sky -> ../../../kernel/xiaomi/*.  Override K/D/T/O
# to build from a non-repo checkout (the local fk/ trees, for example).
K="${K:-$ROOT/../../../kernel/xiaomi/sky}"
D="${D:-$ROOT/../../../kernel/xiaomi/sky-devicetrees}"
T="${T:-$D}"
if command -v cygpath >/dev/null 2>&1; then
	# /tmp is not a path a native gcc can open.
	O="${O:-$(cygpath -m "${TMPDIR:-/tmp}")/sky-dtb-build}"
else
	O="${O:-${TMPDIR:-/tmp}/sky-dtb-build}"
fi
DTC="${DTC:-dtc}"

CAM_BIND="${CAM_BIND:-$ROOT/../../../kernel/xiaomi/sky/techpack/camera/include}"
AUD_BIND="${AUD_BIND:-$ROOT/../../kernel/xiaomi/sky/techpack/audio/include}"

mkdir -p "$O"

build_one() {                        # build_one <src> <out>
	local src="$1" out="$2"
	local pp="$O/$(basename "${out%.dtbo}").pp.dts"
	gcc -E -P -x assembler-with-cpp \
		-I "$K/include" -I "$D/qcom" \
		-I "$T/display/display" -I "$T/display" \
		-I "$T/camera" -I "$T/audio" -I "$T/video" \
		-I "$CAM_BIND" -I "$AUD_BIND" \
		-I "$(dirname "$src")" \
		-undef -D__DTS__ "$src" -o "$pp"
	# -@ keeps __symbols__ so overlay label references can bind.
	"$DTC" -@ -I dts -O dtb -o "$out" "$pp" 2>"$O/dtc.err" || {
		echo "dtc failed on $src" >&2; cat "$O/dtc.err" >&2
		echo "dtc failed on $src"; return 1; }
}

echo "== base device tree =="
build_one "$HERE/sky.dts" "$O/sky.dtb"
mkdir -p "$ROOT/prebuilt/dtbs"
cp "$O/sky.dtb" "$ROOT/prebuilt/dtbs/sky.dtb"

echo "== board overlays =="
# Explicit order: it matches the stock dtbo.img entry layout (msm-id 602
# before 568, 4GB before non-4GB). The bootloader matches on msm-id/board-id
# rather than position, but a stable order keeps the image diffable.
OVER_NAMES=(sky-qrd-4gb-602 sky-qrd-4gb-568 sky-qrd-602 sky-qrd-568)
DTBOS=()
for n in "${OVER_NAMES[@]}"; do
	o="$O/$n.dtbo"
	build_one "$HERE/overlays/$n.dtso" "$o"
	DTBOS+=("$o")
	echo "   $n.dtbo"
done

echo "== dtbo.img =="
python3 "$HERE/pack_dtbo.py" "$O/dtbo.img" "${DTBOS[@]}"
cp "$O/dtbo.img" "$ROOT/prebuilt/dtbo.img"

ls -l "$ROOT/prebuilt/dtbs/sky.dtb" "$ROOT/prebuilt/dtbo.img" | awk '{printf "  %10s  %s\n", $5, $9}'

echo "== source fingerprint =="
bash "$HERE/check-stale.sh" --write
cat "$ROOT/prebuilt/.dts-stamp"
