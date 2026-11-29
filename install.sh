#!/bin/bash
set -euo pipefail
script_dir="$(cd "$(/usr/bin/dirname "$0")" && pwd)"
source "$script_dir/lib/common.sh"
source "$script_dir/lib/ui.sh"
IFS= read -r ui_version < "$script_dir/VERSION"

mode=install
if [[ ${1:-} == --no-ui ]]; then
    mode=plain
    shift
fi
if [[ ${1:-} == --demo ]]; then
    shift
    [[ $# == 0 ]] || die "Usage: $0 [--no-ui] --demo"
    if [[ $mode != plain ]]; then mode=demo; fi
    ui_init "$mode"
    trap 'ui_exit "$?"' EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    run_demo
    exit 0
fi

ui_init "$mode"
if (( ui_enabled )); then
    die() {
        ui_exit 1
        print_error "$*"
        exit 1
    }
fi
trap 'ui_exit "$?"' EXIT
print_banner
start_spinner 'Checking environment and macOS'
setup "$@"
finish_step
start_spinner 'Checking permissions and writable paths'
begin_write
trap 'status=$?; ui_exit "$status"; cleanup' EXIT
finish_step
ui_message "macOS $macos ($arch)"

start_spinner 'Checking the existing plist'
if [[ -f $plist ]]; then
    validate "$plist"
fi
finish_step
if [[ -d $active ]]; then
    ui_total=5
    start_spinner 'Verifying the rollback backup'
    verify_backup
    finish_step
    if [[ -f $plist && $(raw "$enabled" "$plist" || :) == true ]]; then
        ui_complete 'Override already enabled'
        ui_message "Already enabled. Existing rollback backup retained. Reboot manually if pending."
        exit 0
    fi
    if [[ $(/bin/cat "$active/baseline") == missing && ! -e $plist ]] ||
       { [[ -f $plist ]] && /usr/bin/cmp -s "$active/before.plist" "$plist"; }; then
        start_spinner 'Applying and validating the pending override'
        make_temp
        /bin/cp "$active/after.plist" "$temp"
        expected=
        if [[ $(/bin/cat "$active/baseline") == present ]]; then
            expected="$active/before.plist"
        fi
        commit "$expected"
        finish_step
        ui_complete 'Installation complete'
        ui_message "Completed pending installation. Reboot manually."
        exit 0
    fi
    die "The managed setting changed since installation. Existing rollback backup retained."
fi
if [[ -f $plist && $(raw "$enabled" "$plist" || :) == true ]]; then
    ui_complete 'Override already enabled'
    ui_message "Already enabled by an existing override. No changes or rollback ownership taken."
    exit 0
fi

start_spinner 'Preparing the override and rollback backup'
journal=$(/usr/bin/mktemp -d "$state/pending.XXXXXXXX")
if [[ -f $plist ]]; then
    /bin/cp "$plist" "$journal/before.plist"
    echo present > "$journal/baseline"
else
    /usr/bin/plutil -create xml1 "$journal/before.plist"
    echo missing > "$journal/baseline"
fi
/bin/cp "$journal/before.plist" "$journal/after.plist"
if [[ -z $(field_type "$key" "$journal/after.plist" || :) ]]; then
    /usr/bin/plutil -insert "$key" -dictionary "$journal/after.plist"
fi
if [[ -n $(field_type "$enabled" "$journal/after.plist" || :) ]]; then
    /usr/bin/plutil -replace "$enabled" -bool true "$journal/after.plist"
else
    /usr/bin/plutil -insert "$enabled" -bool true "$journal/after.plist"
fi
finish_step
start_spinner 'Validating the prepared plist and backup'
validate "$journal/after.plist"
[[ $(raw "$enabled" "$journal/after.plist") == true ]]
(cd "$journal" && /usr/bin/shasum -a 256 baseline before.plist after.plist > SHA256)
if [[ $(/bin/cat "$journal/baseline") == present ]]; then
    /usr/bin/cmp -s "$journal/before.plist" "$plist" || die "Plist changed during preparation."
else
    [[ ! -e $plist && ! -L $plist ]] || die "Plist appeared during preparation."
fi
/bin/mv "$journal" "$active"
journal=
verify_backup
finish_step
start_spinner 'Applying and validating the feature flag'
make_temp
/bin/cp "$active/after.plist" "$temp"
expected=
if [[ $(/bin/cat "$active/baseline") == present ]]; then
    expected="$active/before.plist"
fi
commit "$expected"
finish_step
ui_complete 'Installation complete'
ui_message "Override installed. SHA-256 rollback backup: $active"
ui_message "Reboot manually to reload the feature-flag cache."
