# Shared by the three entry points. Requires macOS Bash 3.2.
key=ForceSpatialAudioMacOSSupport
enabled="$key.Enabled"
root=/Library/Preferences/FeatureFlags
test_mode=0
temp=
journal=
snapshot=
lock=

die() { printf '%s\n' "$*" >&2; exit 1; }

setup() {
    if [[ $# == 2 && $1 == --test-root ]]; then
        [[ $EUID != 0 && -d $2 && ! -L $2 && $2 == /* ]] ||
            die "Test mode requires an existing absolute directory and a non-root user."
        root=$(cd -P "$2" && pwd)
        [[ -O $root ]] || die "Test directory must belong to the current user."
        case "$root" in /Library|/Library/*|/System|/System/*|/private/var/db|/private/var/db/*)
            die "Use a temporary fixture directory." ;;
        esac
        test_mode=1
    elif [[ $# != 0 ]]; then
        die "Usage: $0 [--test-root /absolute/fixture]"
    fi
    domain="$root/Domain"
    plist="$domain/BluetoothFeatures.plist"
    state="$root/.SpatialAudioIntel"
    active="$state/active"
    [[ $(/usr/bin/uname -s) == Darwin ]] || die "macOS required."
    macos=$(/usr/bin/sw_vers -productVersion)
    arch=$(/usr/bin/uname -m)
    if [[ $(/usr/sbin/sysctl -in hw.optional.arm64 2>/dev/null || :) == 1 ]]; then
        arch=arm64
    fi
}

reject_acl() {
    local listing
    listing=$(/bin/ls -lde "$1") || die "Could not check ACL: $1"
    if printf '%s\n' "$listing" | /usr/bin/grep -Eq '^[[:space:]]*[0-9]+:'; then
        die "Custom ACL detected: $1. Leaving it untouched."
    fi
}

safe_plist_metadata() {
    local attributes
    reject_acl "$1"
    attributes=$(/usr/bin/xattr "$1") || die "Could not check extended attributes: $1"
    [[ -z $attributes ]] || die "Extended attributes detected: $1. Leaving it untouched."
    [[ $(/usr/bin/stat -f %l "$1") == 1 ]] ||
        die "Hard-linked plist detected: $1. Leaving it untouched."
}

safe_paths() {
    local dir
    local directories=("$root" "$domain" "$state" "$active")
    if [[ $test_mode == 0 ]]; then
        directories=(/Library /Library/Preferences "${directories[@]}")
    fi
    for dir in "${directories[@]}"; do
        [[ ! -L $dir && ( ! -e $dir || -d $dir ) ]] ||
            die "Unexpected directory or symlink: $dir"
        if [[ $test_mode == 0 && -e $dir ]]; then
            local mode
            reject_acl "$dir"
            mode=$(/usr/bin/stat -f %Lp "$dir")
            if [[ $(/usr/bin/stat -f %u "$dir") != 0 ]] || (( 8#$mode & 022 )); then
                die "Unsafe ownership or permissions: $dir"
            fi
        fi
    done
    [[ ! -L $plist && ( ! -e $plist || -f $plist ) ]] ||
        die "Expected a regular, non-symlink plist."
    if [[ $test_mode == 0 && -f $plist ]]; then
        local mode
        mode=$(/usr/bin/stat -f %Lp "$plist")
        if [[ $(/usr/bin/stat -f %u "$plist") != 0 ]] || (( 8#$mode & 022 )); then
            die "Unsafe plist ownership or permissions."
        fi
    fi
}

cleanup() {
    [[ -z $temp ]] || /bin/rm -f "$temp"
    [[ -z $snapshot ]] || /bin/rm -f "$snapshot"
    if [[ -n $journal ]]; then
        /bin/rm -f "$journal/before.plist" "$journal/after.plist" "$journal/baseline" "$journal/SHA256"
        /bin/rmdir "$journal"
    fi
    [[ -z $lock ]] || /bin/rmdir "$lock"
    return 0
}

write_exit() {
    local status=$1
    if declare -F ui_exit >/dev/null; then ui_exit "$status"; fi
    cleanup
    return "$status"
}

begin_write() {
    if [[ $test_mode == 0 ]]; then
        [[ $arch == x86_64 ]] || die "Unsupported architecture: $arch. Intel macOS is required."
        [[ $EUID == 0 ]] || die "Run the installer or uninstaller with sudo."
    fi
    [[ ${macos%%.*} -ge 12 ]] || die "Requires macOS 12 or later."
    safe_paths
    if [[ -f $plist ]]; then safe_plist_metadata "$plist"; fi
    trap 'write_exit "$?"' EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    (umask 022; /bin/mkdir -p "$domain")
    (umask 077; /bin/mkdir -p "$state")
    safe_paths
    /bin/mkdir "$state/lock" 2>/dev/null ||
        die "Another operation is active, or a previous run left a lock: $state/lock"
    lock="$state/lock"
}

lint() { /usr/bin/plutil -lint -s "$1"; }
field_type() { /usr/bin/plutil -type "$1" "$2" 2>/dev/null; }
raw() { /usr/bin/plutil -extract "$1" raw -expect bool -o - "$2" 2>/dev/null; }

dictionary_root() {
    /usr/bin/plutil -convert xml1 -o - "$1" |
        /usr/bin/awk '/^<dict([ >\/])/{found=1} END{exit !found}'
}

validate() {
    if ! lint "$1" || ! dictionary_root "$1"; then
        die "Expected a valid dictionary plist: $1"
    fi
    local type
    type=$(field_type "$key" "$1" || :)
    [[ -z $type || $type == dictionary ]] || die "$key has an unexpected type."
    type=$(field_type "$enabled" "$1" || :)
    [[ -z $type || $type == bool ]] || die "$enabled has an unexpected type."
}

empty_dict() {
    /usr/bin/plutil -convert xml1 -o - "$1" |
        /usr/bin/awk '/<key>/{found=1} END{exit found}'
}

empty_flag() {
    /usr/bin/plutil -extract "$key" xml1 -o - "$1" |
        /usr/bin/awk '/<key>/{found=1} END{exit found}'
}

make_temp() { temp=$(/usr/bin/mktemp "$domain/.SpatialAudioIntel.XXXXXXXX"); }

check_current() {
    if [[ -n $1 ]]; then
        if [[ -L $plist ]] || ! /usr/bin/cmp -s "$1" "$plist"; then
            die "Plist changed during preparation. Retry after reviewing its current contents."
        fi
    else
        [[ ! -e $plist && ! -L $plist ]] || die "Plist appeared during preparation."
    fi
}

commit() {
    validate "$temp"
    local staged
    staged=$(/usr/bin/shasum -a 256 < "$temp")
    if [[ -f $plist ]]; then
        safe_plist_metadata "$plist"
        if [[ $test_mode == 0 ]]; then
            /usr/sbin/chown "$(/usr/bin/stat -f '%u:%g' "$plist")" "$temp"
        fi
        /bin/chmod "$(/usr/bin/stat -f %Lp "$plist")" "$temp"
    else
        [[ $test_mode == 1 ]] || /usr/sbin/chown root:wheel "$temp"
        /bin/chmod 0644 "$temp"
    fi
    check_current "$1"
    /bin/mv -fh "$temp" "$plist"
    temp=
    lint "$plist" && [[ $(/usr/bin/shasum -a 256 < "$plist") == "$staged" ]] ||
        die "Installed plist failed integrity validation. Rollback data was retained."
}

verify_backup() {
    local member expected mode
    for member in baseline before.plist after.plist SHA256; do
        [[ -f $active/$member && ! -L $active/$member ]] ||
            die "Backup verification failed: invalid $member."
        if [[ $test_mode == 0 ]]; then
            reject_acl "$active/$member"
            mode=$(/usr/bin/stat -f %Lp "$active/$member")
            if [[ $(/usr/bin/stat -f %u "$active/$member") != 0 ]] || (( 8#$mode & 022 )); then
                die "Unsafe backup file: $member."
            fi
        fi
    done
    # Hash only the three known files. An incomplete or modified manifest fails.
    expected=$(cd "$active" && /usr/bin/shasum -a 256 baseline before.plist after.plist) ||
        die "Backup verification failed."
    printf '%s\n' "$expected" | /usr/bin/cmp -s - "$active/SHA256" ||
        die "Backup verification failed."
}
