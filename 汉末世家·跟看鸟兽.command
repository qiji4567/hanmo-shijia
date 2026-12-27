#!/bin/sh
set -eu
base=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
exec "$base/启动游戏.command" --resolution 1200x760 -- --city=洛阳 --wildlife
