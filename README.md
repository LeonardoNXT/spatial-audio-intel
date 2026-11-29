# Spatial Audio Intel

[![CI](https://github.com/LeonardoNXT/spatial-audio-intel/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/LeonardoNXT/spatial-audio-intel/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Release](https://img.shields.io/github/v/release/LeonardoNXT/spatial-audio-intel)](https://github.com/LeonardoNXT/spatial-audio-intel/releases/latest)

Spatial Audio Intel manages a macOS feature-flag override for native Spatial Audio and Dynamic Head Tracking on Intel Macs and Hackintosh systems. Device compatibility is still being collected. Apple officially lists Apple silicon for this feature.

## Confirmed configuration

| Component | Verified configuration |
| --- | --- |
| Host | Intel Core i9-12900K Hackintosh |
| Bluetooth | Intel AX201 |
| Headphones | AirPods Pro 3 |
| macOS | Tahoe 26.7.3 (25G342) |
| Playback | Dolby Atmos in Music |
| Runtime evidence | `AUSpatialMixerV2`, `spatialization enabled`, `Head Tracking = 1` |
| User verification | Native controls displayed Off, Fixed and Head Tracked. The sound field responded to head movement. |

This is one verified system. Other Intel Macs, Bluetooth controllers and macOS builds are unverified.

## Usage

From the project directory on Intel macOS:

```sh
sudo ./install.sh
./status.sh
sudo ./uninstall.sh
```

Reboot manually after installing or uninstalling to reload the system feature-flag cache. After installation, play supported content through the AirPods and check the Spatial Audio modes in Control Center. The installer uses macOS system tools and Bash 3.2. The optional runtime probe in `status.sh` uses Apple developer tools if already present. It reports the value visible to its own process. Playback and head tracking still depend on the selected route and content.

The only plist value managed is `BluetoothFeatures/ForceSpatialAudioMacOSSupport.Enabled`. The installer preserves other keys, validates the replacement with `plutil` and renames it atomically within the destination directory. An already-enabled unmanaged value is left under its existing ownership. Managed installs keep the pre-install and installed plist with a SHA-256 manifest under `/Library/Preferences/FeatureFlags/.SpatialAudioIntel`. Uninstall verifies that record and restores the previous value while retaining unrelated edits. It refuses unexpected types, conflicting changes to the managed value, and plists with custom ACLs, extended attributes, or hard links. An empty file created by this project may be removed during rollback. Rollback archives remain available.

The scripts make no changes to SIP, EFI, NVRAM, kexts or Apple binaries. They never reboot the machine.

## Relationship to FixA2DP

The verified Hackintosh also used the separately maintained [BlueToolFixup-FixA2DP](https://github.com/hexxyan/BlueToolFixup-FixA2DP) fork to establish normal Bluetooth audio on its AX201. That fix addresses the A2DP audio connection. SpatialAudioIntel only changes the feature flag for spatial-audio capability. It does not ship, install or require that fork.

## Reproduce the plist tests

Run the automated suite as your normal macOS user. All installation and rollback tests use temporary plist fixtures.

```sh
/bin/bash tests/run.sh
```

## AI Usage Disclosure

The project maintainer defined the scope, supplied the test hardware, and manually verified Dolby Atmos, the native Spatial Audio controls, and audible Dynamic Head Tracking on the configuration listed above. OpenAI Codex assisted with the local macOS investigation, wrote and revised the shell tools and documentation, and ran the automated plist tests. Those tests verify installer and rollback behavior. The playback result comes from the maintainer's test and the corresponding runtime observations.

[Richy-Z's earlier publication](https://gist.github.com/Richy-Z/b4b093010c26f198d034329528e0088a) documents this feature flag and its override. [Kyle-Ye's feature-flag investigation](https://gist.github.com/Kyle-Ye/e16730b59a733af37083873339b0e7a0?permalink_comment_id=5095454) describes boot-time cache loading. SpatialAudioIntel makes no claim of first discovery.

The confirmed result applies to one Intel Hackintosh, one macOS build and one headphone configuration. Compatibility with other Intel systems, controllers, headsets, or macOS releases remains unverified. The feature flag and runtime query use private macOS interfaces that may change. SpatialAudioIntel does not generate or distribute EFI configurations, kexts, Apple binaries, or raw diagnostics.

Report compatibility or bugs using the issue templates. Share only hardware models, OS build, sanitized status and brief observations. Omit serial numbers, device addresses, raw logs and binary files.

## License

[MIT](LICENSE)
