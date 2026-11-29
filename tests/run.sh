#!/bin/bash
# Run with the macOS system Bash and without sudo.
set -euo pipefail
export LC_ALL=C
[[ $EUID != 0 ]] || { echo "Run this suite without sudo." >&2; exit 2; }
repo=$(cd "$(/usr/bin/dirname "$0")/.." && pwd -P)
suite=$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/spatialaudiointel-suite.XXXXXXXX")
trap '/bin/chmod -R u+rwX "$suite"; /bin/rm -rf "$suite"' EXIT
key=ForceSpatialAudioMacOSSupport
passed=0
failed=0
total=0

install_fixture() { /bin/bash "$repo/install.sh" --no-ui --test-root "$root"; }
uninstall_fixture() { /bin/bash "$repo/uninstall.sh" --test-root "$root"; }
enabled() { /usr/bin/plutil -extract "$key.Enabled" raw -expect bool -o - "$plist"; }
value() { /usr/bin/plutil -extract "$1" raw -o - "$plist"; }
expect_failure() {
    local status=0
    "$@" > "$root/expected-error" 2>&1 || status=$?
    [[ $status != 0 ]]
}
old_plist() {
    /bin/mkdir -p "$root/Domain"
    /usr/bin/plutil -create xml1 "$plist"
    /usr/bin/plutil -insert "$key" -json '{"Enabled":false,"Keep":7}' "$plist"
    /usr/bin/plutil -insert OtherVendor -json '{"Enabled":true}' "$plist"
}
copy_entrypoints() {
    /bin/mkdir "$root/code"
    /bin/cp -R "$repo/lib" "$repo/install.sh" "$repo/VERSION" "$root/code/"
}
inject_before_rename() {
    copy_entrypoints
    INJECT_LINE=$1 /usr/bin/perl -i -pe '
        if (/^    check_current "\$1"$/) { $_ .= "    $ENV{INJECT_LINE}\n"; $seen++ }
        END { exit($seen == 1 ? 0 : 1) }
    ' "$root/code/lib/common.sh"
}
test_new() {
    install_fixture
    [[ $(enabled) == true && $(/usr/bin/stat -f %Lp "$plist") == 644 ]]
    /usr/bin/plutil -lint -s "$plist"
}
test_existing() {
    old_plist
    /bin/chmod 0640 "$plist"
    install_fixture
    [[ $(enabled) == true && $(value "$key.Keep") == 7 ]]
    [[ $(/usr/bin/stat -f %Lp "$plist") == 640 ]]
}
test_third_party() {
    old_plist
    install_fixture
    [[ $(value OtherVendor.Enabled) == true ]]
    uninstall_fixture
    [[ $(value OtherVendor.Enabled) == true ]]
}
test_idempotent() {
    install_fixture
    /bin/cp "$plist" "$root/first"
    /bin/cp "$active/SHA256" "$root/manifest"
    local inode
    inode=$(/usr/bin/stat -f %i "$plist")
    install_fixture
    /usr/bin/cmp "$root/first" "$plist"
    /usr/bin/cmp "$root/manifest" "$active/SHA256"
    [[ $(/usr/bin/stat -f %i "$plist") == "$inode" ]]
}
test_restore_absent() {
    install_fixture
    uninstall_fixture
    [[ ! -e $plist && ! -e $active ]]
}
test_restore_binary() {
    old_plist
    /usr/bin/plutil -convert binary1 "$plist"
    /bin/cp "$plist" "$root/before"
    install_fixture
    uninstall_fixture
    /usr/bin/cmp "$root/before" "$plist"
}
test_later_changes() {
    old_plist
    install_fixture
    /usr/bin/plutil -replace OtherVendor.Enabled -bool false "$plist"
    /usr/bin/plutil -insert "$key.Later" -integer 42 "$plist"
    uninstall_fixture
    [[ $(enabled) == false && $(value OtherVendor.Enabled) == false && $(value "$key.Later") == 42 ]]
}
test_managed_conflict() {
    install_fixture
    /usr/bin/plutil -replace "$key.Enabled" -bool false "$plist"
    expect_failure uninstall_fixture
    [[ $(enabled) == false && -d $active ]]
}
test_unmanaged() {
    old_plist
    /usr/bin/plutil -replace "$key.Enabled" -bool true "$plist"
    install_fixture
    uninstall_fixture
    [[ $(enabled) == true && ! -e $active ]]
}
test_corrupt_backup() {
    install_fixture
    printf 'corruption\n' >> "$active/before.plist"
    expect_failure uninstall_fixture
    [[ $(enabled) == true && -d $active ]]
}
test_incomplete_manifest() {
    install_fixture
    (cd "$active" && /usr/bin/shasum -a 256 after.plist > SHA256)
    expect_failure uninstall_fixture
    [[ $(enabled) == true && -d $active ]]
}
test_invalid_plist() {
    /bin/mkdir "$root/Domain"
    printf 'bad plist\n' > "$plist"
    expect_failure install_fixture
    [[ $(/bin/cat "$plist") == 'bad plist' && ! -e $active ]]
}
test_large_plist() {
    /bin/mkdir "$root/Domain"
    {
        printf '<plist version="1.0"><dict>\n'
        /usr/bin/awk 'BEGIN {for(i=0;i<6000;i++) printf "<key>ThirdParty%d</key><integer>%d</integer>\n",i,i}'
        printf '</dict></plist>\n'
    } > "$plist"
    install_fixture
    [[ $(enabled) == true && $(value ThirdParty5999) == 5999 ]]
}
test_permissions() {
    /bin/mkdir "$root/Domain"
    /bin/chmod 0555 "$root/Domain"
    expect_failure install_fixture
    [[ ! -e $plist ]]
}
test_xattr() {
    old_plist
    /usr/bin/xattr -w org.spatialaudiointel.test keep "$plist"
    expect_failure install_fixture
    /usr/bin/grep -qi 'extended attributes' "$root/expected-error"
    [[ $(enabled) == false && $(/usr/bin/xattr -p org.spatialaudiointel.test "$plist") == keep ]]
}
test_acl() {
    old_plist
    /bin/chmod +a "$(/usr/bin/id -un) allow read" "$plist"
    expect_failure install_fixture
    /usr/bin/grep -qi 'ACL' "$root/expected-error"
    [[ $(enabled) == false ]]
}
test_failure_recovery() {
    old_plist
    /bin/cp "$plist" "$root/before"
    inject_before_rename /usr/bin/false
    expect_failure /bin/bash "$root/code/install.sh" --no-ui --test-root "$root"
    /usr/bin/cmp "$root/before" "$plist"
    [[ -d $active && ! -e $root/.SpatialAudioIntel/lock ]]
    install_fixture
    [[ $(enabled) == true ]]
    uninstall_fixture
    /usr/bin/cmp "$root/before" "$plist"
}
test_sigint() {
    inject_before_rename 'kill -INT "$$"'
    local status=0
    /bin/bash "$root/code/install.sh" --no-ui --test-root "$root" || status=$?
    [[ $status == 130 && ! -e $plist && -d $active && ! -e $root/.SpatialAudioIntel/lock ]]
    install_fixture
    [[ $(enabled) == true ]]
}
test_architecture() {
    copy_entrypoints
    FIXTURE_ROOT=$root /usr/bin/perl -i -pe '
        s{^root=.*}{root="$ENV{FIXTURE_ROOT}"};
        s{^    arch=.*}{    arch=arm64};
    ' "$root/code/lib/common.sh"
    expect_failure /bin/bash "$root/code/install.sh" --no-ui
    /usr/bin/grep -qi 'unsupported architecture.*arm64' "$root/expected-error"
    [[ ! -e $plist && ! -d $root/.SpatialAudioIntel ]]
}
test_demo() {
    copy_entrypoints
    FIXTURE_ROOT=$root /usr/bin/perl -i -pe 's{^root=.*}{root="$ENV{FIXTURE_ROOT}"};' "$root/code/lib/common.sh"
    /bin/bash "$root/code/install.sh" --demo > "$root/demo" 2>&1
    /usr/bin/grep -q 'Installation simulated successfully' "$root/demo"
    [[ ! -d $root/Domain && ! -d $root/.SpatialAudioIntel ]]
}
test_native_bash() {
    [[ $(/bin/bash -c 'echo "$BASH_VERSION"') == 3.2.* ]]
    local file
    for file in "$repo"/{install,uninstall,status}.sh "$repo"/lib/*.sh; do
        /bin/bash -n "$file"
    done
    install_fixture
    /bin/bash "$repo/status.sh" --test-root "$root" > "$root/status"
    /usr/bin/grep -q 'Configured override: true' "$root/status"
}
test_atomic() {
    old_plist
    /bin/cp "$plist" "$root/before"
    exec 7< "$plist"
    local inode
    inode=$(/usr/bin/stat -f %i "$plist")
    install_fixture
    /bin/cat <&7 > "$root/open-generation"
    exec 7<&-
    /usr/bin/cmp "$root/before" "$root/open-generation"
    [[ $(/usr/bin/stat -f %i "$plist") != "$inode" ]]
    (cd "$active" && /usr/bin/shasum -a 256 -c SHA256)
    /usr/bin/cmp "$active/after.plist" "$plist"
    /usr/bin/plutil -lint -s "$plist"
}
test_symlink() {
    /bin/mkdir "$root/Domain"
    printf 'unchanged\n' > "$root/target"
    /bin/ln -s "$root/target" "$plist"
    expect_failure install_fixture
    [[ $(/bin/cat "$root/target") == unchanged && -L $plist ]]
}

test_hardlink() {
    old_plist
    /bin/ln "$plist" "$root/also-original"
    expect_failure install_fixture
    /usr/bin/grep -qi 'hard-linked' "$root/expected-error"
    [[ $(enabled) == false ]]
    /usr/bin/cmp "$root/also-original" "$plist"
}
test_concurrent_edit() {
    old_plist
    copy_entrypoints
    /usr/bin/perl -i -pe '
        if (/^    check_current "\$1"$/) {
            $_ = qq{    /usr/bin/plutil -insert DuringInstall -bool true "\$plist"\n} . $_;
            $seen++;
        }
        END { exit($seen == 1 ? 0 : 1) }
    ' "$root/code/lib/common.sh"
    expect_failure /bin/bash "$root/code/install.sh" --no-ui --test-root "$root"
    /usr/bin/grep -qi 'changed during preparation' "$root/expected-error"
    [[ $(enabled) == false && $(value DuringInstall) == true && -d $active ]]
}
test_changed_after_rename() {
    copy_entrypoints
    /usr/bin/perl -i -pe '
        if (m{^    /bin/mv -fh "\$temp" "\$plist"$}) {
            $_ .= qq{    /usr/bin/plutil -insert DuringInstall -bool true "\$plist"\n};
            $seen++;
        }
        END { exit($seen == 1 ? 0 : 1) }
    ' "$root/code/lib/common.sh"
    expect_failure /bin/bash "$root/code/install.sh" --no-ui --test-root "$root"
    /usr/bin/grep -qi 'failed integrity validation' "$root/expected-error"
    [[ $(value DuringInstall) == true && -d $active ]]
    uninstall_fixture
    [[ $(value DuringInstall) == true && -z $(enabled 2>/dev/null || :) ]]
}
test_invalid_type() {
    old_plist
    /usr/bin/plutil -replace "$key.Enabled" -string false "$plist"
    /bin/cp "$plist" "$root/before"
    expect_failure install_fixture
    /usr/bin/grep -qi 'unexpected type' "$root/expected-error"
    /usr/bin/cmp "$root/before" "$plist"
    [[ ! -e $active ]]
}

for test in test_new test_existing test_third_party test_idempotent test_restore_absent \
    test_restore_binary test_later_changes test_managed_conflict test_unmanaged test_corrupt_backup \
    test_incomplete_manifest test_invalid_plist test_large_plist test_permissions test_xattr \
    test_acl test_failure_recovery test_sigint test_architecture test_demo test_native_bash \
    test_atomic test_symlink test_hardlink test_concurrent_edit test_changed_after_rename test_invalid_type; do
    total=$((total + 1))
    root="$suite/$test"
    /bin/mkdir "$root"
    plist="$root/Domain/BluetoothFeatures.plist"
    active="$root/.SpatialAudioIntel/active"
    # Keep errexit active inside the test, even when collecting a failure.
    set +e
    (set -e; "$test") > "$root/output" 2>&1
    result=$?
    set -e
    if [[ $result == 0 ]]; then
        printf 'PASS %s\n' "$test"
        passed=$((passed + 1))
    else
        printf 'FAIL %s (%s)\n' "$test" "$result"
        /bin/cat "$root/output"
        if [[ -f $root/expected-error ]]; then /bin/cat "$root/expected-error"; fi
        failed=$((failed + 1))
    fi
done
printf 'TOTAL=%d PASS=%d FAIL=%d\n' "$total" "$passed" "$failed"
[[ $failed == 0 ]]
