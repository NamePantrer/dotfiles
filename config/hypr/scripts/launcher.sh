#!/usr/bin/env bash
# App launcher (SUPER+Space): rofi drun; a second press closes it.
set -euo pipefail
pkill -x rofi && exit 0
exec rofi -show drun
