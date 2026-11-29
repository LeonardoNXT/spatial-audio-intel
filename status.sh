#!/bin/bash
set -euo pipefail
source "$(CDPATH='' cd -- "$(/usr/bin/dirname "$0")" && pwd -P)/lib/common.sh"
setup "$@"
safe_paths
printf 'macOS %s (%s)\n' "$macos" "$arch"
if [[ -f $plist ]]; then
    validate "$plist"
    printf 'Configured override: %s\n' "$(raw "$enabled" "$plist" || echo absent)"
else
    echo "Configured override: absent"
fi
if [[ -d $active ]]; then
    verify_backup
    echo "Managed rollback backup: verified"
elif [[ -d $state && ! -x $state ]]; then
    echo "Managed rollback backup: run status with sudo to verify"
fi
if [[ $test_mode == 1 ]]; then
    echo "Runtime value: skipped in fixture mode"
    exit 0
fi

if [[ $EUID == 0 ]]; then
    echo "Runtime value: run status as your normal user to query it."
    exit 0
fi

# A compiler is optional. Avoid triggering the Command Line Tools install prompt.
if ! /usr/bin/xcode-select -p >/dev/null 2>&1; then
    echo "Runtime value: unavailable (no existing Apple developer tools)"
    exit 0
fi
work=$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/spatialaudiointel-status.XXXXXXXX")
trap '/bin/rm -f "$work/probe"; /bin/rmdir "$work"' EXIT
if /usr/bin/clang -x c - -o "$work/probe" 2>/dev/null <<'C'
#include <dlfcn.h>
#include <stdbool.h>
#include <stdio.h>
int main(void) {
    typedef bool (*FeatureQuery)(const char *, const char *);
    FeatureQuery query = (FeatureQuery)dlsym(RTLD_DEFAULT, "_os_feature_enabled_impl");
    if (!query) return 1;
    puts(query("BluetoothFeatures", "ForceSpatialAudioMacOSSupport") ? "true" : "false");
    return 0;
}
C
then
    if value=$("$work/probe" 2>/dev/null); then
        printf 'Runtime value (current process): %s\n' "$value"
        exit 0
    fi
fi
echo "Runtime value: unavailable"
