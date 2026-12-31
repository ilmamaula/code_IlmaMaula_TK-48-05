#!/usr/bin/env bash
set -euo pipefail

ts="$(date -Iseconds)"
script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
found=""
if command -v quartus_sh >/dev/null 2>&1; then
    found="$(command -v quartus_sh)"
else
    for candidate in \
        "$script_dir/../../Ghibran_Assignment/.tools/quartus-lite/24.1std/quartus/bin/quartus_sh" \
        "$script_dir/../../.tools/quartus-lite/24.1std/quartus/bin/quartus_sh" \
        /opt/intelFPGA*/*/quartus/bin/quartus_sh \
        /opt/altera*/*/quartus/bin/quartus_sh \
        "$HOME"/intelFPGA*/*/quartus/bin/quartus_sh \
        "$HOME"/altera*/*/quartus/bin/quartus_sh \
        /mnt/c/intelFPGA*/*/quartus/bin64/quartus_sh.exe \
        /mnt/c/altera*/*/quartus/bin64/quartus_sh.exe; do
        if [[ -x "$candidate" ]]; then
            found="$candidate"
            break
        fi
    done
fi

if [[ -n "$found" ]]; then
    echo "STATUS: QUARTUS_FOUND"
    echo "Binary: $found"
    echo "Timestamp: $ts"
    "$found" --version
else
    echo "STATUS: QUARTUS_NOT_INSTALLED"
    echo "Timestamp: $ts"
fi
