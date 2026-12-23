#!/bin/sh
# Copyright 2026 Nitin Bansal
# SPDX-License-Identifier: MIT

set -eu
demo=${1:?expected path to the demo binary}

# Pass a raw byte through argv that a Rattle string cannot represent.
output=$("$demo" --name "$(printf '\377')" 2>&1) || {
    echo "$output" >&2
    exit 1
}
if [ "$output" != "error: argument 2 is not valid UTF-8" ]; then
    echo "unexpected output: $output" >&2
    exit 1
fi

[ "$("$demo" --name "Zoë")" = "Hello, Zoë!" ]
