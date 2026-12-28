# PS5 on CachyOS, and one bootstrap repo for several distros

Research date: 2026-12-29. Scope: whether a jailbroken PS5 can be the main dev machine, which desktop to run on it, and whether this repo can set it up. This is a decision reference, not an installation procedure. Nothing was installed, and nothing was tested on a PS5. Hardware results are reported by the projects or their users unless marked otherwise.

## Verdict

1. **PS5 as the main dev machine: viable as a second machine, not yet as the only one.** GPU, display, network and USB work on supported consoles. Every cold start needs the exploit again. The image project is about nine weeks old, has one main author, and stores your files unencrypted. Keep the MacBook as the machine that holds the only copy of anything.
2. **Desktop: keep the image's KDE Plasma session and add your portable tools.** Add plain Hyprland later as a second session if you miss tiling. Do not install Omarchy over this image. Omarchy's own packages would fight the PS5 boot files and the PS5 updater.
3. **Portability: the command-line half moves over, the desktop half does not.** Every package you list except `widevine` exists for x86_64. The mise lock file has no x86_64 entries, and two tools resolve to the wrong binary.
4. **Repo: turn this repo into the shared one.** Keep plain bash, stow and mise. Add a `shared/` directory and a small `cachyos/` entry script. Leave `omarchy/bootstrap.sh` at its current path.

## Check these first

| Check | Why it decides the project |
| --- | --- |
| System software version, under Settings, System, System Software | The loader lists 3.00 to 7.61 and 11.00 to 13.60 for the Phat and Slim, and 11.00 to 13.60 for the Pro. Its maintainers answer "No" on 14.00 and higher. You cannot downgrade. [1] Release notes mention 10.xx support, but the README list omits it and an open issue reports a failure on 10.40. [2][3] |
| Model: Phat, Slim or Pro, and the CFI number | The author tests on one launch model, CFI-1016B on 13.60. The 2026-12-20 image was not tested on a Slim or Pro. [4][5] |
| HDMI chip, with `sudo dmesg \| grep "HDMI IC"` once Linux runs | FLAVA3 has HDR and 12-bit colour. VERDE, in the Slim, is limited to 8-bit without HDR. [5] |
| Your own monitor | "Linux boots, but no picture" is still an open report on a CFI-12xx with FLAVA3 and two monitors. [6] |

You also need to decide:

- **Is an unencrypted disk acceptable?** If not, stop here. The image has no disk encryption step.
- **Will this console stay off PSN?** Sony's terms allow it to suspend the console and the account. [7][8]
- **USB SSD or M.2?** Start with a USB SSD. It leaves the internal storage alone.
- **Is KDE acceptable for the first few weeks?** If only Omarchy will do, wait for the Omarchy image described below.

## 1. The PS5 as a dev machine

### Use a newer image than the one you linked

`image-2026-12-20` has been replaced by `image-2026-12-26`. [9] The older release notes say "a fresh flash has not been booted yet". [4] The newer one adds GPU hang recovery and includes `git`, and it hides Sleep when rest mode is off, because the console seemed to hang without that. Its author has not tested flashing it to a USB drive and starting it through the loader, or running it on a Slim or Pro. The only fresh start tested was from an M.2 copy with a warm restart. [9] The official loader also released v2.6 on 2026-12-28, with firmware support up to 13.60. [2] The image author asks users to prefer a newer official loader over the attached build. [4]

### What the image contains

| Item | `image-2026-12-20` |
| --- | --- |
| Base | Arch Linux with the generic `[cachyos]` repository listed after Arch's own. It reports itself as "Arch Linux". [4][10] |
| CachyOS v3 packages | Not enabled. The official recipe avoids them because they replace glibc and pacman during the image build. [10] |
| Session | Steam Gaming Mode at boot, KDE Plasma as the desktop. No login manager. A tty1 autologin starts the session. [4][10] |
| Kernel | 7.3.8-pc8fe5, with the ps5-linux patches and eight more. [11] |
| Mesa | Arch's `extra/mesa`, chosen explicitly. [10] The exact version in the image is unknown, because I did not download it. |
| Layout | FAT32 boot partition mounted at `/boot/efi`, ext4 root that grows on first boot, zram swap. [10][12] |
| Default login | `steam` / `steam`, with SSH password login on. [4] |
| Install | Write the image to a USB SSD. The M.2 route is experimental and erases the M.2 drive. [5][13] |

So "CachyOS" here means Arch plus some CachyOS packages. The repo should treat it as an Arch target.

### Starting it

The exploit does not persist. Rebooting Linux returns to PS5 OS, and you run the exploit and loader again. [5] A home-screen app can store the exploit on the console, so this does not need a PC or the internet each time. [14] Unattended reboots, for example after a power cut, will not come back to Linux.

### Hardware state

| Part | State |
| --- | --- |
| GPU | Accelerated. H.264, HEVC and VP9 decode work. AV1 decode does not exist on this chip. [1][5] |
| Display | 1080p and 1440p up to 144 Hz, 4K at 60 Hz. 4K at 120 Hz is untested. [5] |
| Audio | HDMI audio works, but is missing at 4K on some TVs and on some monitors. [1][4] |
| Ethernet | Supported on all models. [1] |
| Wi-Fi | Works with a patched driver. The 2026-12-20 image can lose it after a warm restart. [4] |
| Bluetooth | Works. A device paired in both systems uses the PS5 OS pairing. [4] |
| USB | Use the rear ports or the front USB-C port for the SSD. The front USB-A port is USB 2.0. [5] |
| M.2 | Supported from firmware 4.00. Linux takes the whole drive. [1] |
| RAM | 16 GB shared with the GPU. With 4 GB set as VRAM, Linux shows 10.3 GiB. The default is 512 MB of VRAM. [5] |
| Sleep | Experimental and off by default. The kernel project says to "expect it to not work properly". [15] |
| Fan | A quiet curve is installed. The firmware forces full speed at 90 °C. [5] |
| Idle power | Users measured 71 W, 120 W and 128 to 137 W on Ubuntu images. [16] These predate the CPU frequency driver, so measure your own. |

One defect matters for development. Kernel timers have 1 ms resolution unless `tsc=reliable` is on the kernel command line. This is open upstream and still reported on 7.3.11. [17][18]

### Updates

- **`pacman -Syu` should not replace the kernel.** The PS5 boots `/boot/efi/bzImage`, and no Arch, CachyOS or Omarchy repository I checked carries `linux-ps5`. The image's own updater runs `pacman -Syu`. [19] This is inferred from the source, not tested.
- **Installing the wrong package can.** Installing `wine` offered to replace `linux-ps5` with the stock `linux`. The reporter says accepting would leave the console unbootable, and that `IgnorePkg` does not prevent it. [20] Read every pacman prompt that mentions `linux`. A bootstrap script should list a transaction first and stop if it would remove `linux-ps5` or install `linux`.
- **Kernel updates come from this one project.** Its script downloads a prebuilt kernel, checks a SHA-256 file from the same repository, and keeps one backup for rollback. [21] Package updates cannot be rolled back. [5]
- **Mesa updates arrive through Arch.** A Mesa regression would reach you without PS5 testing.

### Trust and risk

- **Few people.** `abrocoma` made 118 of the 122 commits, and both the account and the repo date from 2026-10-25. The upstream loader and kernel projects are active and have several contributors.
- **No signatures found.** The images and kernels have checksums, but I found no signature on them. The commit I checked is unsigned. The checksums sit beside the files, so they catch corruption, not a compromised account. The kernel sources and patches are published. [11]
- **Weak local security.** The official recipe this image builds on sets autologin, passwordless sudo and SSH passwords. [10] Its kernel command line includes `mitigations=off`. [22] Check whether your image still has the sudo rule.
- **Console bans.** Sony's PS5 licence forbids bypassing system security and lets Sony disable the console online or offline. [7] The PSN terms include account and console suspension. [8] I found no evidence of how often either happens to Linux users.
- **Firmware updates.** An automatic update past 13.60 would end Linux on that console. The loader guide says to disable automatic updates. [1]
- **Data loss.** Users report full freezes under memory pressure, and SSDs that are not found at boot. [4][23]

If you go ahead, change the password before connecting it to a network, then turn off SSH password login. Give it its own SSH key and GitHub login that you can revoke. Do not restore `~/.gnupg`, `~/.password-store`, `~/.azure` or `~/.databrickscfg`, which the current script suggests at `omarchy/bootstrap.sh:408`. Push work often.

## 2. Which desktop

| Route | Assessment |
| --- | --- |
| **Image's KDE plus your portable tools** | Recommended. It is the desktop the image ships and its author uses. |
| **Plain Hyprland as a second session** | Reasonable later. Arch packages Hyprland 0.57.2. I found no report of it running on a PS5. The image's session script only starts Plasma or Gamescope, so it needs a new entry. [24] |
| **Omarchy over the image** | Avoid, for the reasons below. |
| **Official PS5 Arch image** | A good fallback. It ships Sway, has several maintainers, and lacks this image's display fixes. [5][25] |
| **PS5 Omarchy image** | Not available. [Pull request 41][26] has been open since October. Its author says the image was never built. |

Omarchy supports x86 through its own ISO, which wipes or partitions a drive and always encrypts it. Its manual does not list CachyOS or the PS5. [27][28] The x86 package would conflict with this image in five ways:

- **Boot loader.** `omarchy` depends on `omarchy-boot`, which pulls in Limine and its initramfs hook. The PS5 does not use a boot loader. [29]
- **Initramfs.** Omarchy replaces the `HOOKS` line. [30] The PS5 image sets that line deliberately, so the root drive is found after the handover from PS5 OS. [10]
- **Login.** Omarchy enables `greetd`. The image uses tty1 autologin.
- **Updates.** Omarchy blocks direct `pacman -Syu`. [31] The PS5 updater runs exactly that, so its package step would fail.
- **Mirrors.** Omarchy pairs its packages with its own Arch snapshot. Mixing it with live Arch mirrors broke an update in December. [32]

The community script `omarchy-on-cachyos` expects a normal CachyOS install with Btrfs and Snapper, and advises against KDE. It was last pushed in June. [33] It does not fit this image.

Revisit Omarchy if pull request 41 is merged and someone reports it running on your model. The pull request targets Omarchy 4.0.6 and SDDM. Omarchy is now 4.6.3 and uses `greetd`, so expect rework.

## 3. What in this repo moves over

### Steps

| Step | Class | Evidence and action |
| --- | --- | --- |
| Entry checks | Omarchy only | `omarchy/bootstrap.sh:125` exits without `omarchy-pkg-add`. Lines 52 to 68 are Arch-family, but tell you to run `omarchy update`. |
| KEYBOARD | Apple only | `:157-203` matches Apple keyboards. Skip it. `omarchy/keyd/default.conf:8-10` says the Dygma Raise must not be remapped. |
| LAYOUT | Omarchy only | `:213-215` imports Omarchy's Python code. On KDE, set `nz` with variant `mao` once by hand. |
| PACKAGES | Arch family | `:81` and `:88` need `pacman` and `paru` or `yay` in place of the Omarchy commands. |
| APPS | Omarchy only | `:255-265`. On this target, install Zen, Ghostty and ncspot as packages. |
| Zen DRM | Needs replacement | `:95-112` needs the `widevine` package, which I did not find for x86_64. Zen should download its own copy. That is an inference to test. |
| WEBAPPS | Omarchy only | `:275`. The list has no entries, so skip it. |
| MISE | Portable, with fixes | `:280-303` has no Omarchy dependency. See below. |
| DOTFILES | Portable, with fixes | `:306-330` needs only `stow`. The backup messages mention Omarchy. |
| HYPR | Mixed | `input.lua` uses Hyprland's own API. `bindings.lua:10,14-15` uses Omarchy's `o` helper. `monitors.lua:4-5` is for the Mac's display. |
| BAR | Omarchy only | `:348-358`, `bar/restore.sh:7` and the widget's `qs.Commons` and `qs.Ui` imports. |
| POWER | Omarchy only | `:361-372` edits Omarchy's `shell.json`. |
| BASH | Portable, with a fix | `:387-388` reads `$OMARCHY_PATH`. Guard those two lines. |

`pkg-drift.sh:15` also calls `omarchy-pkg-defaults`. `packages/ncspot/PKGBUILD:6` is aarch64 only and not needed, because Arch x86_64 has ncspot 1.5.0.

The repo calls these Omarchy commands: `omarchy-pkg-add`, `omarchy-pkg-aur-add`, `omarchy-pkg-defaults`, `omarchy-install-browser`, `omarchy-default-browser`, `omarchy-install-terminal`, `omarchy-install-gaming-steam`, `omarchy-webapp-install`, `omarchy-shell`, `omarchy-shell-config`, `omarchy-power-present` and `omarchy-capture-screenshot`. It depends on these paths: `$OMARCHY_PATH/default/input-methods`, `$OMARCHY_PATH/default/bash/inputrc`, `~/.config/omarchy/shell.json` and `~/.config/omarchy/plugins/`.

### Packages

I compared the lists with the live x86_64 databases for Arch, CachyOS and Omarchy, and with the AUR, on 2026-12-29.

| List | Result on x86_64 |
| --- | --- |
| `pacman.txt` | All in Arch except two. `zen-browser-bin` is in `[cachyos]`. `widevine` is missing. |
| `pacman-later.txt` | All in Arch except `visual-studio-code-bin`, which is in the AUR. |
| `aur.txt` | Empty. |
| `aur-later.txt` | `sc-im`, `gtypist` and `mprocs` are all in the AUR. |

The new target also needs tools that Omarchy installs for you, listed at `pacman.txt:10-12`. Examples are neovim, tmux, starship, fzf, ripgrep, docker, uv and mise.

### mise

`omarchy/mise/mise.lock` holds only `linux-arm64` entries. I ran `mise lock --platform linux-x64` on a temporary copy. All 32 tools resolved, but two got the wrong file:

| Tool | Wrong result | Cause |
| --- | --- | --- |
| `terminal-browser` | `terminal-browser-linux-arm64.tar.gz` | The ARM file name is fixed at `mise/config.toml:49`. |
| `kepubify` | `kepubify-linux-32bit` | mise guessed. The correct file is `kepubify-linux-64bit`. |

Setting `asset_pattern` per platform fixed both, and kept the ARM entries correct, in the same temporary copy. One config and one lock file can therefore serve both machines. I did not install the tools on x86_64. The npm and PyPI lock files are not tied to ARM: the PyPI ones list x86_64 wheels.

### Dotfiles

The image's user is `steam`, but the Dotfiles repo has `/home/kmichaels` in `zellij/.config/zellij/config.kdl:303,314,318`, `zellij/.config/zellij/layouts/default.kdl:106` and `helix/.config/helix/languages.toml:25,233`. Make those paths independent of the user name. Renaming the image's user would mean changing its autologin too.

## 4. How the repo should look

This repo should become the shared one. A second repo would need copies of the mise files, package list and dotfiles step, and every version bump would happen twice. `AGENTS.md` already describes this repo as a reproducible setup for other devices.

| Option | Fit for one maintainer with stow and mise |
| --- | --- |
| **Bash, shared steps, one entry script per target** | Recommended. No new tool, and the working script stays recognisable. |
| Ansible | Has a [pacman module][34], but adds Python, YAML and an inventory for two machines you sit at. |
| chezmoi | Handles [differences between machines][35] well. It would replace stow, which is not the problem here. |
| Nix with home-manager | You moved from Nix flakes to mise already. It would not manage the PS5 kernel or pacman packages. |
| distrobox | Useful for isolating a project. It does not set up the host. |

### Smallest layout

```text
shared/
├── steps.sh          log, warn, put, list, and the mise, dotfiles and bash steps
├── mise/             config.toml, mise.lock, locks/
├── ghostty/linux.conf
└── packages/arch.txt packages both targets install with pacman
omarchy/              bootstrap.sh and everything Omarchy or Mac specific
cachyos/
├── bootstrap.sh      sources shared/steps.sh, installs with pacman and paru
└── packages.txt      what Omarchy would have provided
```

This keeps the repo's existing top-level style. Your global `LAYOUT-01` rule would put implementation under `src/`, which would change the documented `omarchy/bootstrap.sh` path. Decide which rule wins before step 3.

Each target has its own entry script, so no distro detection or profile system is needed. A script calls the steps it wants, in order. Kernel, boot files, fan and display stay with the PS5 project's updater, and `cachyos/bootstrap.sh` must not touch them.

The boundary for a later distro is the package manager. An Arch-based one can reuse `packages/arch.txt`. Any other needs its own directory and package list, and can still use the mise and dotfiles steps. Do not build for that until you have a real machine.

### Migration order

Each item is one commit, and the MacBook keeps working after each.

1. Fix the two mise tools and add `linux-x64` to the lock file. This helps on its own.
2. Remove the fixed user name from the Dotfiles repo.
3. Move the shared functions, mise files and package list into `shared/`. Keep `omarchy/bootstrap.sh` where it is, with the same `SKIP_` names. Update `pkg-drift.sh` in the same commit.
4. Add `cachyos/bootstrap.sh` with packages, mise, dotfiles and bash only.
5. Add a README, then rename the GitHub repo if you want. Leave the installed path `~/.local/lib/omarchy-move-plan` alone, because the timer uses it (`power/omarchy-idle-power.service:6`).

### Testing without a PS5

- **MacBook path.** After step 3, run `bash -n`, `tests/bar-restore.sh`, and the moved steps against a temporary `HOME`. Compare the files they write with those from the old script.
- **Packages, mise and dotfiles.** Run `cachyos/bootstrap.sh` in the [`cachyos/cachyos`][36] or [`archlinux`][37] container on an x86_64 GitHub Actions runner. Both images are amd64. Arch plus the `[cachyos]` repo is closer to the PS5 image. This needs a workflow and a push, which you would approve.
- **This MacBook.** Podman and x86_64 emulation are installed, but its kernel uses 16 KB memory pages, which may break some x86_64 programs. I did not try it. Do not rely on it.
- **KDE or Hyprland session.** Use a VM on an x86_64 PC. It cannot test PS5 graphics, sleep, Wi-Fi or booting.

## What is still unknown

- Your console's model, firmware and HDMI chip.
- Whether Hyprland runs well on the PS5.
- The exact Mesa version, sudo rule and disk contents of the unofficial image.
- Idle power and noise with the current kernel.
- Whether every mise tool installs and runs on x86_64. Only the downloads were resolved.
- How often Sony bans consoles that run Linux.

## Suggested next step

Do migration steps 1 and 2 now, since they are useful whatever you decide about the PS5. Check the console's firmware before writing `cachyos/bootstrap.sh`. If it is supported, flash the newest image whose notes report a tested USB flash on your model. If none does, use `image-2026-12-26` or newer and expect that the first boot may fail. Use it for two weeks with no unique data on it.

## Sources

Sources were read on 2026-12-29. READMEs and issues without a commit in the link can change.

[1]: https://github.com/ps5-linux/ps5-linux-loader/blob/18933307a0ef7a1c8f3f667532083c61adf0f0e1/README.md
[2]: https://github.com/ps5-linux/ps5-linux-loader/releases/tag/v2.6
[3]: https://github.com/ps5-linux/ps5-linux-loader/issues/96
[4]: https://github.com/abrocoma/PS5-CachyOS/releases/tag/image-2026-12-20
[5]: https://github.com/abrocoma/PS5-CachyOS/blob/ab4507f9f3b61675502457a0ba2a648438720fbb/README.md
[6]: https://github.com/ps5-linux/ps5-linux-patches/issues/52
[7]: https://doc.dl.playstation.net/doc/ps5-eula/ps5_eula_en.html
[8]: https://www.playstation.com/en-us/legal/psn-terms-of-service/
[9]: https://github.com/abrocoma/PS5-CachyOS/releases/tag/image-2026-12-26
[10]: https://github.com/ps5-linux/ps5-linux-image/blob/6493ce357349721770e78a008f51b1db78a040ae/distros/cachyos/image.yaml
[11]: https://github.com/abrocoma/PS5-CachyOS/releases/download/image-2026-12-20/KERNEL-SOURCE.md
[12]: https://github.com/ps5-linux/ps5-linux-image/blob/6493ce357349721770e78a008f51b1db78a040ae/distros/shared/fstab
[13]: https://github.com/abrocoma/PS5-CachyOS/blob/ab4507f9f3b61675502457a0ba2a648438720fbb/m2linux/README.md
[14]: https://github.com/itsPLK/ps5-webkit-autoloader/blob/8736becf670a0471a24cad09dee19c393d63e8a4/README.md
[15]: https://github.com/ps5-linux/ps5-linux-patches/blob/309a293991c1c619513d827a2cb5ac4dd685c2c0/README.md#suspend-and-rest-mode
[16]: https://github.com/ps5-linux/ps5-linux-loader/issues/83
[17]: https://github.com/ps5-linux/ps5-linux-image/issues/62
[18]: https://github.com/abrocoma/PS5-CachyOS/issues/14
[19]: https://github.com/abrocoma/PS5-CachyOS/blob/ab4507f9f3b61675502457a0ba2a648438720fbb/scripts/update.sh#L452
[20]: https://github.com/ps5-linux/ps5-linux-image/issues/42
[21]: https://github.com/abrocoma/PS5-CachyOS/blob/ab4507f9f3b61675502457a0ba2a648438720fbb/scripts/update-kernel.sh
[22]: https://github.com/ps5-linux/ps5-linux-image/blob/6493ce357349721770e78a008f51b1db78a040ae/boot/cmdline.txt
[23]: https://github.com/ps5-linux/ps5-linux-image/issues/59
[24]: https://github.com/ps5-linux/ps5-linux-image/blob/6493ce357349721770e78a008f51b1db78a040ae/distros/cachyos/files/ps5-tty-session.sh
[25]: https://github.com/ps5-linux/ps5-linux-image/blob/6493ce357349721770e78a008f51b1db78a040ae/distros/arch/image.yaml
[26]: https://github.com/ps5-linux/ps5-linux-image/pull/41
[27]: https://github.com/omacom/omarchy/blob/9eb923f8d6e0ef0f9f954807f4ada8158c684b98/manual/02-getting-started.md
[28]: https://github.com/omacom/omarchy/blob/9eb923f8d6e0ef0f9f954807f4ada8158c684b98/manual/03-omarchy-on.md
[29]: https://pkgs.omarchy.org/stable/x86_64/omarchy.db
[30]: https://github.com/omacom/omarchy/blob/9eb923f8d6e0ef0f9f954807f4ada8158c684b98/etc/mkinitcpio.conf.d/00-omarchy-hooks.conf
[31]: https://github.com/omacom/omarchy/blob/9eb923f8d6e0ef0f9f954807f4ada8158c684b98/bin/omarchy-update-pacman-guard
[32]: https://github.com/omacom/omarchy/issues/22172
[33]: https://github.com/mroboff/omarchy-on-cachyos/blob/23e75654b170b609e0aa4a7b0ba6f30fa460cbc3/README.md
[34]: https://docs.ansible.com/ansible/latest/collections/community/general/pacman_module.html
[35]: https://www.chezmoi.io/user-guide/manage-machine-to-machine-differences/
[36]: https://hub.docker.com/r/cachyos/cachyos
[37]: https://hub.docker.com/_/archlinux
