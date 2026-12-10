# M1 Air sleep and battery drain

Research date: 2026-12-11. Scope: this MacBook Air M1, J313, and safe options for preserving its session during overnight or multi-day storage. This is a hardware decision reference, not an installation procedure. No system settings, firmware or packages changed during this research.

## Recommendation

Keep the current sleep configuration for now. Shut down for long gaps when battery preservation matters. Measure one uninterrupted unplugged sleep before changing anything.

Investigate a supported Omarchy kernel release containing the newer legacy-firmware sleep fixes before considering a startup-firmware migration. Upstream now reports working deep sleep on J313 with the same 13.5 OS firmware generation as this machine. A firmware migration is therefore not established as necessary. The reported test machine had system firmware 27.2, whereas this machine reports 15.6. Compatibility with that older system firmware remains unresolved. [3][4]

Do not force `deep` on the installed kernel. Do not reinstall Omarchy just to try to obtain newer firmware. Do not enable hibernation by changing a kernel option alone. [1][2][6][8]

## What the live machine establishes

Read-only checks on 2026-12-11:

| Item | Observed value |
| --- | --- |
| Hardware | Apple MacBook Air M1, A2337, J313 |
| Kernel package | `linux-aurora 7.3.0.aurora7-1` |
| Running kernel | `7.3.0-7-1-ARCH` |
| Boot packages | `aura 1.0.0b18.r20261203-2`, `uboot-aurora 2026.07.aurora12-1`, `omarchy-mac-boot 20261204-1` |
| OS firmware | `chosen/asahi,os-fw-version`: `13.5` |
| System firmware | `chosen/asahi,system-fw-version`: `15.6` |
| GPU and display firmware compatibility | `13.5.0` |
| Sleep selection | `/sys/power/mem_sleep`: `[s2idle] deep` |
| Hibernation | `CONFIG_HIBERNATION` is not set; `/sys/power/state` has only `freeze mem` |
| Swap | Only `/dev/zram0`, which cannot retain an image through power-off |
| Battery full energy | 41.7012 Wh, versus 49.9548 Wh design, about 83.5% |
| Battery cycles | 319 |

The current boot recorded two successful `s2idle` suspends and zero failures. Both followed lid closure and resumed on lid opening. This establishes that ordinary lid-triggered sleep works in those intervals. It does not measure overnight consumption or rule out an intermittent hang.

The boot log explains the selected mode:

```text
deep sleep: /soc/dcp@231c00000 firmware-compat 13.5.0 has no deep-sleep wake path
deep sleep: /soc/gpu@206400000 firmware-compat 13.5.0 has no deep-sleep GPU backend
deep sleep needs the parts named above: s2idle stays the default
```

The installed kernel deliberately retains lighter sleep on legacy M1 firmware. `deep` appearing in the list does not mean the complete driver combination can resume. Its GPU backend refuses an explicit deep-sleep request. [1][2]

On AC, `/etc/systemd/logind.conf.d/30-lid-external-power.conf` ignores lid closure to support docking. Battery lid closure retains the default suspend action. A delay inhibitor lets Omarchy lock before suspend; it is not an indefinite sleep blocker. Investigate docking and unplugging separately if failures happen when removing the laptop from its desk.

Retrievable local evidence:

```sh
pacman -Q linux-aurora aura uboot-aurora omarchy-mac-boot
systemd-analyze cat-config systemd/sleep.conf
systemd-analyze cat-config systemd/logind.conf
systemd-inhibit --list
journalctl -k -b --grep='apple-sleep|PM: suspend|lid open'
journalctl -u systemd-suspend.service -u systemd-logind --since '4 days ago'
grep . /sys/power/suspend_stats/{success,fail}
zgrep CONFIG_HIBERNATION /proc/config.gz
swapon --show
```

Firmware properties live under `/sys/firmware/devicetree/base/chosen/`. They are NUL-terminated strings. GPU and DCP `apple,firmware-compat` values are big-endian 32-bit cells under `soc/`.

## The newer kernel route

Two upstream changes address the reasons the installed kernel refuses deep sleep:

- [Legacy GPU sleep support, PR 4313][4], replaces the legacy backend's unconditional refusal with commit-time firmware stop and warm restart. Its original hardware tests were on an M2 Pro, so that PR alone is not M1 acceptance evidence.
- [M1 13.5 display stop and restart, PR 5021][3], merged on December 7, adds the missing T8103 display recovery. Its author reports a committed deep sleep on an accelerated J313 desktop with OS firmware 13.5 and system firmware 27.2. Display, GPU, Wi-Fi, Bluetooth, NVMe and PipeWire worked after wake.

PR 5021 also reports a same-boot, unplugged comparison using the battery coulomb counter:

| Mode | Test duration | Average power |
| --- | --- | --- |
| `s2idle` | 5 minutes | 0.694 W |
| Committed deep sleep | 10 minutes | 0.133 W |

That is about an 81% reduction in that short test. Applied only as an illustration to this laptop's current 41.7 Wh capacity, the rates imply about 20% versus 3.8% of capacity over 12 hours. These are extrapolations, not measured overnight results or a prediction for this laptop. Entry and wake costs affect short tests.

Limits of the evidence:

- The test used system firmware 27.2, not this machine's 15.6.
- The deep-sleep change remains opt-in in the PR's described configuration.
- The external USB-C display path was not hardware-tested in that report. This matters for our dock and monitor.
- An upstream merge is not a released Omarchy package. The installed package predates the December 7 display fix. Cached `pacman -Si` metadata still lists `aurora7`; it was not refreshed and does not establish the latest remote release.
- No custom kernel was built or booted here. No battery-drain reduction was reproduced here.

The acceptance decision should depend on a released Omarchy kernel and matching boot-package guidance, confirmation of the supported system-firmware floor, repeated successful wakes on this laptop, and a measured overnight improvement. Do not copy the report's Secure Enclave module parameters as a generic sleep tweak.

## What a firmware upgrade would involve

Apple Silicon has separate system firmware and per-installation OS firmware. The Linux installation's small macOS startup container supplies coprocessor firmware. Updating the main macOS installation does not by itself replace that container. Aurora's startup-firmware documentation explains this distinction and the proposed upgrade mechanism. [5]

The upstream Aurora installer admits J313 to a pinned 27.2 startup image when the host runs macOS 27.2 or newer. However, its J313 qualification report verifies boot and hardware operation, not reliable deep sleep: its recorded `s2idle` test passed twice and hung on the third cycle. Later Wi-Fi work reports 10 successful `s2idle` cycles with that newer firmware. These results belong to their exact software combinations. [9][10]

Aurora describes a second startup container, called a slot, so the existing Linux filesystem and old boot path can remain. Its document says the app executor is not wired. Its Linux implementation also lacks a shipped partition step, temporary-default handling for Recovery, and complete end-to-end hardware qualification. Some lower-level operations write Secure Enclave policy and cannot be undone from Linux. This is development work, not a supported maintenance command for this machine. [5]

Omarchy's installer README documents reinstalling by removing the existing installation first. That destroys its Linux data. Its checked-in engine metadata lists OS firmware 13.5 and 14.8.3, not 27.2. Release catalogs can select other engine artifacts, so this metadata alone does not establish every released install's choice. It does establish no basis for promising that a reinstall will deliver 27.2. [6][7]

The installed `omarchy update firmware` invokes `fwupdmgr`. It is not the Apple startup-container migration described above. No supported in-place Omarchy startup-firmware migration was found in the official manual, installer README, installed commands or inspected sources. [5][6][11]

## Hibernation is progressing, but is not a supported option here

Omarchy's public manual still says hibernation is unavailable on Apple Silicon. The current kernel confirms it is disabled. [8]

There is newer experimental M1 work. Open upstream [PR 5229][12] reports repeated cold hibernation and session restoration on a 16 GiB J313 with OS firmware 13.5 and system firmware 27.2. It requires a companion Aura change, kernel changes, persistent encrypted swap and resume integration. Its checklist still has incomplete acceptance items. This qualifies the earlier statement that hibernation is unavailable: it is unavailable in this supported installation, not absent from all development work.

Do not enable it through a swap file and configuration changes alone. Wait for kernel, boot loader and distribution integration with supported recovery guidance. Suspend-then-hibernate cannot work without that foundation.

## Establish the symptom before selecting a change

Two different problems can leave a closed laptop dead: continuous drain during successful lighter sleep, or an intermittent failed suspend or wake. A separate J313 report describes hangs ending at suspend entry, including reports on newer kernels. That is a reason to check our logs, not proof this laptop has the same fault. [13]

For one baseline interval:

1. Save work. Disconnect the dock, monitor and all USB devices. Unplug power while the lid is open.
2. Record the timestamp, `energy_now` and `energy_full` under `/sys/class/power_supply/macsmc-battery/`, and the suspend success/failure counters.
3. Close the lid for a known interval, ideally overnight, starting with enough charge to avoid a flat battery.
4. Open it and record the same values before attaching power. Check the kernel journal for the entry mode, exit, failures and intervening wakes.
5. Calculate average watts as the difference in `energy_now`, divided by 1,000,000 and then by elapsed hours. Calculate capacity loss per hour against `energy_full`.

If it cannot resume, record that separately. A log ending at suspend entry does not distinguish successful sleep followed by power loss from a suspend or resume hang.

No recording hook or retained test was installed. If a single interval cannot distinguish these cases, agree on temporary instrumentation before changing the machine.

## Sources and follow-up triggers

Sources were read on 2026-12-11. Hardware results below are author-reported, not independently reproduced here.

[1]: https://github.com/omacom/omarchy-pkgs/pull/4713
[2]: https://github.com/aurora-silicon/linux/pull/4207
[3]: https://github.com/aurora-silicon/linux/pull/5021
[4]: https://github.com/aurora-silicon/linux/pull/4313
[5]: https://github.com/aurora-silicon/aurora-installer/blob/7701cf9b4fdb3c3f039b37e06e5c194dee732033/macOS/docs/startup-firmware-update.md
[6]: https://github.com/omacom/omarchy-mac-installer/blob/5bf0e891f8f9a7f905b58cec717a1a091c4b3339/README.md#update-remove-and-recover
[7]: https://github.com/omacom/omarchy-mac-installer/blob/5bf0e891f8f9a7f905b58cec717a1a091c4b3339/Engine/installer_data.json
[8]: https://omarchy.org/manual/mac-support/
[9]: https://github.com/aurora-silicon/aurora-installer/pull/332
[10]: https://github.com/aurora-silicon/linux/pull/3970
[11]: https://github.com/omacom/omarchy/blob/quattro/bin/omarchy-update-firmware
[12]: https://github.com/aurora-silicon/linux/pull/5229
[13]: https://github.com/omacom/linux-aurora/issues/555

Revisit when Omarchy ships the legacy GPU and T8103 13.5 display fixes, publishes a supported startup-firmware migration, or releases integrated M1 hibernation support. First confirm the exact package contents and firmware requirements. Do not treat a matching kernel version number or an upstream merge as hardware acceptance.
