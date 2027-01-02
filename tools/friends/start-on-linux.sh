#!/bin/sh
# Starts the card table on Linux. Some programs forget while unpacking which files may be started.
cd "$(dirname "$0")" || exit 1
chmod +x CardTable.x86_64
exec ./CardTable.x86_64 "$@"
