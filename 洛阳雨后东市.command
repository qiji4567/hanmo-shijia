#!/bin/sh
set -eu
base=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
exec "$base/启动游戏.command" --resolution 1440x900 res://luoyang/market.tscn "$@"
