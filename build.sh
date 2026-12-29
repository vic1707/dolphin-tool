#!/bin/sh
# Builds dolphin-tool from a Dolphin checkout (submodules included) and packs it for mise:
#   dist/dolphin-tool-v<version>-<os>-<arch>.tar.gz  holding  bin/dolphin-tool, COPYING
#
#   ./build.sh SOURCE VERSION
#
# Only dolphin-tool's target is built, with Dolphin's bundled libraries (Externals) and everything
# it doesn't use turned off. Linux: inside Alpine, linked statically against musl. macOS: against
# the system's libraries only.
set -eu
source=$(cd "$1" && pwd)
version=$2
build=$PWD/build
mkdir -p "$build" dist

case $(uname -s) in
	Linux) os=linux ;;
	Darwin) os=macos ;;
	*) echo "unsupported OS: $(uname -s)" >&2 && exit 1 ;;
esac

case $os-$(uname -m) in
	*-x86_64) arch=x86_64 ;;
	linux-aarch64 | linux-arm64) arch=aarch64 ;;
	macos-arm64) arch=arm64 ;;
	*) echo "unsupported architecture: $(uname -m)" >&2 && exit 1 ;;
esac

set -- \
	-DCMAKE_BUILD_TYPE=Release \
	-DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
	-DDISTRIBUTOR="vic1707/dolphin-tool" \
	-DENABLE_CLI_TOOL=ON \
	-DENABLE_QT=OFF \
	-DENABLE_NOGUI=OFF \
	-DENABLE_TESTS=OFF \
	-DENABLE_AUTOUPDATE=OFF \
	-DENABLE_ALSA=OFF \
	-DENABLE_PULSEAUDIO=OFF \
	-DENABLE_CUBEB=OFF \
	-DENABLE_LLVM=OFF \
	-DENABLE_VULKAN=OFF \
	-DENABLE_SDL=OFF \
	-DENABLE_LTO=ON \
	-DENCODE_FRAMEDUMPS=OFF \
	-DUSE_SYSTEM_LIBS=OFF \
	-DUSE_UPNP=OFF \
	-DUSE_DISCORD_PRESENCE=OFF \
	-DUSE_MGBA=OFF \
	-DUSE_SYSTEM_ICONV=ON \
	-Wno-dev

if [ "$os" = linux ]; then
	# Alpine's libusb-dev ships a static archive: without the shared one, the linker takes it.
	rm -f "$(pkg-config --variable=libdir libusb-1.0)"/libusb-1.0*.so*
	set -- "$@" \
		-DCMAKE_EXE_LINKER_FLAGS="-static -Wl,--gc-sections" \
		-DUSE_SYSTEM_LIBUSB=ON \
		-DENABLE_X11=OFF \
		-DENABLE_EGL=OFF \
		-DENABLE_HWDB=OFF \
		-DENABLE_EVDEV=OFF \
		-DENABLE_BLUEZ=OFF
else
	set -- "$@" \
		-DCMAKE_EXE_LINKER_FLAGS="-Wl,-dead_strip" \
		-DSKIP_POSTPROCESS_BUNDLE=ON \
		-DUSE_SYSTEM_BZIP2=ON \
		-DUSE_SYSTEM_CURL=ON
fi

cmake -S "$source" -B "$build" "$@"
cmake --build "$build" --target dolphin-tool --parallel "$(getconf _NPROCESSORS_ONLN)"

stage=$(mktemp -d)
mkdir "$stage/bin"
cp "$build/Binaries/dolphin-tool" "$stage/bin/"
strip "$stage/bin/dolphin-tool"
if [ "$os" = macos ]; then
	# strip breaks the linker's ad-hoc signature, which Apple Silicon needs to run it: sign it again.
	codesign --force --sign - "$stage/bin/dolphin-tool"
	codesign --verify --strict "$stage/bin/dolphin-tool"
fi
cp "$source/COPYING" "$stage/"

# Smoke test: it runs, and lists its commands.
"$stage/bin/dolphin-tool" --help > "$stage/help.txt" 2>&1 || true
cat "$stage/help.txt"
grep -q convert "$stage/help.txt"
rm "$stage/help.txt"

if [ "$os" = linux ]; then
	file "$stage/bin/dolphin-tool" | tee /dev/stderr | grep -Eq 'statically linked|static-pie linked'
else
	otool -L "$stage/bin/dolphin-tool"
	if otool -L "$stage/bin/dolphin-tool" | tail -n +2 | grep -v -E '^[[:space:]]+(/usr/lib/|/System/Library/)'; then
		echo "linked against libraries outside macOS" >&2 && exit 1
	fi
fi

archive=dist/dolphin-tool-v$version-$os-$arch.tar.gz
COPYFILE_DISABLE=1 tar -czf "$archive" -C "$stage" bin COPYING # no macOS ._* files
echo "packed $archive"
