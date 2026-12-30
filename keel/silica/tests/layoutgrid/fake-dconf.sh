#!/bin/sh
# SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
# SPDX-License-Identifier: MIT
#
# A `dconf` for the layout grid tests (KEEL_DCONF): `read
# /sailfish/silica/layoutgrid` prints $KEEL_TEST_LAYOUT_GRID (nothing when it
# is unset, as dconf does for an unset key); every other key is unset.
if [ "$1" = read ] && [ "$2" = /sailfish/silica/layoutgrid ]; then
    [ -n "${KEEL_TEST_LAYOUT_GRID:-}" ] && printf '%s\n' "$KEEL_TEST_LAYOUT_GRID"
fi
exit 0
