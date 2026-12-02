#!/usr/bin/env bash
# Cycle the power tile: saver -> balanced -> performance -> max.
# max is msi-ec shift_mode=turbo (see qs-icons.sh).
set -euo pipefail
exec "$(dirname "$0")/qs-icons.sh" power-cycle
