#!/bin/bash
set -euo pipefail
source "$(CDPATH='' cd -- "$(/usr/bin/dirname "$0")" && pwd -P)/lib/common.sh"
setup "$@"
safe_paths
if [[ $test_mode == 0 && $EUID != 0 && -d $state && ! -x $state ]]; then
    die "Run the uninstaller with sudo to access the rollback record."
fi
if [[ ! -d $active ]]; then
    echo "No SpatialAudioIntel-managed installation."
    exit 0
fi
begin_write
verify_backup
baseline=$(/bin/cat "$active/baseline")
before=$(raw "$enabled" "$active/before.plist" || :)
current=
if [[ -f $plist ]]; then
    snapshot=$(/usr/bin/mktemp "$state/current.XXXXXXXX")
    /bin/cp "$plist" "$snapshot"
    validate "$snapshot"
    current=$(raw "$enabled" "$snapshot" || :)
fi
if [[ $current != true && $current != "$before" ]]; then
    die "The managed value was changed later. Leaving it and the backup intact."
fi

if [[ $current == true ]]; then
    make_temp
    if /usr/bin/cmp -s "$active/after.plist" "$snapshot"; then
        if [[ $baseline == present ]]; then
            /bin/cp "$active/before.plist" "$temp"
            commit "$snapshot"
        else
            safe_plist_metadata "$plist"
            check_current "$snapshot"
            /bin/rm "$plist"
        fi
    else
        /bin/cp "$snapshot" "$temp"
        if [[ -n $before ]]; then
            /usr/bin/plutil -replace "$enabled" -bool "$before" "$temp"
        else
            /usr/bin/plutil -remove "$enabled" "$temp"
            if [[ -z $(field_type "$key" "$active/before.plist" || :) ]] &&
               empty_flag "$temp"; then
                /usr/bin/plutil -remove "$key" "$temp"
            fi
        fi
        validate "$temp"
        if [[ $baseline == missing ]] && empty_dict "$temp"; then
            safe_plist_metadata "$plist"
            check_current "$snapshot"
            /bin/rm "$plist"
        else
            commit "$snapshot"
        fi
    fi
fi

archive=$(/usr/bin/mktemp -d "$state/rollback.XXXXXXXX")
/bin/mv "$active" "$archive/transaction"
echo "Rollback complete. Verified backup retained at $archive/transaction."
echo "Reboot manually to reload the feature-flag cache."
