#!/bin/sh
# Starts Tapped Out Isle on Linux. Some programs forget while unpacking which files may be started.
cd "$(dirname "$0")" || exit 1
chmod +x TappedOutIsle.x86_64
exec ./TappedOutIsle.x86_64 "$@"
