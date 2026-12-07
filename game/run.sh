#!/usr/bin/env bash
# Run the game. Under WSL there is no GPU Vulkan driver, so Godot's default
# (Vulkan) would render on the CPU (llvmpipe, ~10 fps). OpenGL through Mesa's
# d3d12 driver reaches the real GPU instead. Extra arguments pass through,
# e.g. ./run.sh -- --autoplay
GODOT="${GODOT:-$HOME/tools/godot-4.7.2/godot}"
cd "$(dirname "$0")"
if grep -qi microsoft /proc/version 2>/dev/null && [ -e /dev/dxg ]; then
	export GALLIUM_DRIVER=d3d12
	exec "$GODOT" --path . --rendering-method gl_compatibility "$@"
fi
exec "$GODOT" --path . "$@"
