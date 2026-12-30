# macOS target: decisions

Choices for a `macos/` setup beside `omarchy/` and `cachyos/`, made one at a time. Nothing is
built yet. The first machine is the M1 MacBook Air (8 GB) described in `PLAN.md` §1, which also
boots Omarchy.

## What it is for

- **Standby.** The MacBook should keep its charge when closed and left for several days. Omarchy on
  it does not do that well today (`docs/m1-sleep.md`).
- **Omarchy's feel, on macOS.** Oberon is now the main workstation and keeps the real desktop. If
  the trial is good, macOS could become the MacBook's main system again.
- **Agents can look after it.** Prefer tools with text settings, a command line and readable logs,
  so an agent can find and fix problems. Where macOS insists on a person, such as app permissions,
  write the step down.

## Choices

| # | Topic | Choice | Date |
|---|---|---|---|
| 1 | macOS version | Start on 26, then follow the latest stable version | 2026-12-30 |
| 2 | Window manager | Open | |
| 3 | Super key and shortcuts | Open | |
| 4 | Key mapper | Open | |
| 5 | Installer and package lists | Open | |
| 6 | Themes | Open | |
| 7 | Bar and widgets | Open | |
| 8 | Launcher and menu | Open | |
| 9 | Terminal, shell and dotfiles | Open | |
| 10 | Other apps | Open | |
| 11 | Updates, backups, undo and agent access | Open | |

### 1. macOS version

**Start on 26. After that, stay on the latest stable version.**

- 26 is the oldest version that runs OmniWM, the closest match to Hyprland found so far.
- 27 is already the latest, but it waits while this Mac also boots Omarchy. It hid Asahi-based
  installs from the boot picker, and its firmware made older Linux kernels power off
  ([Asahi](https://asahilinux.org/2026/06/progress-report-7-1/)). The published fixes are for Asahi
  and Fedora, and are not confirmed for Omarchy.
- Move to 27 once a fix is confirmed for Omarchy, or once Omarchy is no longer needed on this Mac.
- A Mac with only macOS on it can go straight to the latest stable version.
- Before any macOS upgrade, back up both systems: firmware updates can only be undone with a full
  restore. Choose 26 by name, because Software Update may offer 27.
