#!/bin/sh
# SPDX-FileCopyrightText: 2026 apt-get-update <spam@neptune.one>
# SPDX-License-Identifier: MIT
#
# A `dconf` for the defaultAllowedOrientations tests (KEEL_DCONF): `read
# /desktop/sailfish/silica/default_allowed_orientations` prints
# $KEEL_TEST_DEFAULT_ALLOWED_ORIENTATIONS (nothing when it is unset, as dconf
# does for an unset key); every other key is unset.
if [ "$1" = read ] && [ "$2" = /desktop/sailfish/silica/default_allowed_orientations ]; then
    [ -n "${KEEL_TEST_DEFAULT_ALLOWED_ORIENTATIONS:-}" ] && printf '%s\n' "$KEEL_TEST_DEFAULT_ALLOWED_ORIENTATIONS"
fi
exit 0
