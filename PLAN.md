# Omarchy on this MacBook Air: research & plan (rev 3)

Rev 3 (2026-12-04): no Citrix/Outlook/Teams on Linux, leave the Dygma alone,
Māori macrons matter, Nix is out (mise instead), and keybindings are stock
Omarchy plus a Windows-style screenshot key.

Sources: current `omacom/omarchy` (`4f6d4a8`), `omacom/omarchy-mac-installer`,
`omacom/omarchy-mac-pkgs` (Mac manual), the live aarch64 package and file
databases, the AUR, the mise registry and docs, Ghostty's source, xkeyboard-config
and keyd. The files in `omarchy/` are drafts that follow this plan.

---

## TL;DR

1. **Install:** M1 Air is officially supported by *Omarchy for Apple Silicon*.
   Run `brew install omacom/mac/omarchy` from macOS. It installs next to
   macOS (dual boot), with no USB stick.
2. **Typing (Colemak-DH + Caps→Ctrl + SpaceFN):** **keyd** does what Karabiner
   does, on the built-in keyboard only. `omarchy/keyd/default.conf` matches
   your `karabiner.json` 1:1 (checked by script).
3. **Macrons:** the XKB **Māori layout (`nz:mao`)** works like macOS's Māori input
   source: **Right Option + a/e/i/o/u = ā ē ī ō ū** in one chord. It's set
   through Omarchy's own keyboard setting, so fcitx5 stays in sync.
4. **Shortcuts:** stock Omarchy keybindings, which are Windows/Linux-style
   (Ctrl+C/V in apps, Ctrl+arrows by word, Alt+Tab, Super = Cmd for the window
   manager). The one addition is **Super+Shift+S = screenshot**, as on
   Windows (§4).
5. **Software:** everything you use on this Mac has an aarch64 Linux source
   **except** Bazecor (not needed), SoundSource, the Spotify/Zoom desktop apps
   (web apps instead) and git-credential-manager (use `gh`). Text files:
   - `shared/packages/arch.txt` + `packages/pacman.txt` (51 day-one packages) + `pacman-later.txt` (14
     optional, installed with `bootstrap.sh later`). The lists were checked
     against aarch64 repos during planning; Chawan and `lsp-plugins-lv2` were
     later added from stable.
   - `shared/mise/config.toml` (32 **exact-pinned** tools, with a checksummed
     `mise.lock`; all resolve for linux-arm64)
   - `packages/aur-later.txt` (3 optional; nothing on day one compiles from the AUR)
6. **Versions:** Omarchy's *stable* channel uses a **frozen snapshot** of
   Arch Linux ARM, currently Oct 2026. It only moves when you run `omarchy update`,
   and each update takes a snapshot you can boot back into. mise pins are exact
   and only move with `mise up --bump`.
7. **One command after first login:** `omarchy/bootstrap.sh` sets up keyd,
   the layout, packages, mise tools, dotfiles and keybindings. Rehearse it in a
   *Try Omarchy* VM first.

---

## 1. This machine

| | |
|---|---|
| Model | MacBook Air (M1, 2020), 8 GB RAM, 500 GB SSD |
| macOS | 15 or newer ✔ (installer requirement) |
| Disk | 494 GB APFS container: macOS uses ~245 GB, **250 GB unallocated** after `nix-collect-garbage` (Nix store now 64 GB). **Omarchy gets 180 GB**, leaving macOS ~70 GB free. |
| Time Machine | Not used (your call). Copy keys and important files off-machine instead (§7). |

What works on an M1 Air (Mac manual): GPU, display, keyboard/trackpad (**loaded
early, so they work at the disk-password prompt**), Wi-Fi, Bluetooth, audio,
camera, battery/lid, an external display over USB-C, Steam (through FEX).
Caveats: wake only by opening the lid or pressing power; no Print Screen key;
partial hardware video decode; no Touch ID.

### 1.1 Desk setup: Dell D6000 dock + ViewSonic XG270QC (tested 2026-12-05)

**Use:** power and peripherals through the **D6000** on one USB-C port, and a
**USB-C → HDMI cable straight to the monitor** on the other port. That gives
**2560x1440 at 144 Hz**, and Omarchy remembers the mode for this monitor
(`~/.local/state/omarchy/monitors/settings`).

The connector has appeared as both `DP-1` and `DP-2`. Bootstrap requests 10-bit
output on both because the monitor panel's port rule took precedence over a
rule matching the ViewSonic's description. This also requests 10-bit for any
other display on those ports.

Why not run the monitor through the dock:

- The dock's **DisplayPort** outputs are driven by a **DisplayLink** chip
  (USB graphics; `17e9:6006` in the logs). They stay dark without the
  proprietary `evdi-dkms` + `displaylink` driver, and Omarchy doesn't ship it.
  evdi 1.15.1 did compile against `linux-aurora` 7.3 in a test build, but it
  isn't installed. DisplayLink on Asahi usually tops out at 60 Hz, adds lag above
  1080p, and has been reported to break hardware acceleration.
- The dock's **HDMI** output uses USB-C DP alt mode (native GPU, no driver) and
  works, but only up to **1440p at 60 Hz** or 1080p at 120 Hz. The limit
  is about 300 MHz of pixel rate (Dell rates this port at 4K at 30 Hz), most
  likely an HDMI 1.4-class converter inside the dock. 1440p at 120 Hz needs
  about 500 MHz, so no setting can unlock it.
- The display driver sometimes logs `dcp_dptx_connect: failed to assert AP HPD:
  -110` during hotplug, even when the display comes up shortly afterward. This
  is distinct from the persistent black screen below.
- The M1 Air has only two USB-C ports, so this setup uses both.

**Plug order matters (verified 2026-12-06 on Aurora `7.3.0-7-1-ARCH`).**
With the D6000 plugged in first and its video outputs unused, the direct
adapter negotiated DisplayPort Alt Mode but the ViewSonic stayed black.
The kernel said the display on `USB-C Left-back` was waiting for a free external
pipeline; leaving both cables in place and waiting did not help. Unplugging
only the dock restored 1440p at 144 Hz; reconnecting it afterward restored power
and peripherals without knocking out the display. Clamshell then worked.

Both USB-C partners reported Alt Mode active. The likely explanation is that
the D6000 can claim the M1 Air's single native external display pipeline when
connected first, even without a monitor plugged into the dock. Use **display
first, dock second** (see `RUNSHEET.md` §Desk docking and black-screen recovery).
No driver or DisplayLink changes were needed. The dock's upstream connection
was **480 Mb/s (USB 2)** even with the display unplugged, so treat USB speed as
a separate issue.

### 1.2 Sleep battery drain

See [M1 Air sleep research](docs/m1-sleep.md) for the live firmware findings,
upstream deep-sleep and hibernation work, and the decision about upgrades.
Do not force deep sleep on the installed kernel or reinstall to change firmware.
No sleep settings changed during the research.

---

## 2. Install flow and the keyboard traps

| # | Where | What happens | Keyboard |
|---|---|---|---|
| 0 | macOS | Backups, prep the repo (§7), rehearse in a VM | Karabiner |
| 1 | macOS | `brew install omacom/mac/omarchy` → check, plan the disk, download, shrink APFS | Karabiner |
| 2 | **macOS Recovery** | Choose Omarchy at startup → enter your **macOS owner password** → create a **recovery account** | ⚠ Plain US QWERTY. Read the keycaps, or use the Raise. |
| 3 | First boot (console) | Language → keyboard (**choose "English (US)"**) → timezone → user → **password** (= login + disk password, no recovery key) | Same |
| 4 | First login | `bootstrap.sh` (§6) | US until keyd starts |
| 5 | Every boot | Disk-unlock screen → desktop | US: keyd isn't running yet (§3.4) |

Don't pick "English (US, Colemak)" in step 3. It's plain Colemak, which differs
from DH in 10 letters, so you'd set a password you didn't mean to. Choosing US
keeps everything stock. You can change the password afterwards with **Update ›
Password**, which changes the disk and login passwords together.

---

## 3. Typing: Colemak-DH, Caps→Ctrl, SpaceFN, macrons

### 3.1 How it fits together

```
built-in keyboard ─► keyd (Colemak-DH, Caps→Ctrl, SpaceFN) ─┐
                                                            ├─► XKB nz(mao) ─► apps
Dygma Raise (does its own thing in firmware) ───────────────┘     (US + Right-Option macrons)
```

This is the same structure you have on macOS: Karabiner remaps the internal
keyboard, and the "Māori" input source adds Option-macrons on top of US.

- **keyd** (official `extra` repo) works below the desktop, like Karabiner's
  virtual keyboard. Hyprland, the lock screen, the login screen, text consoles,
  fcitx5 and games all see the remapped keys, so there's no per-app layout
  fiddling as on Asahi.
  `[ids]` matches only the Apple internal keyboard. Bootstrap computes keyd's
  **full** id for it (`05ac:0281:<hash>`). The short `k:05ac:0281` form also
  grabs the trackpad, which shares that vendor:product, and kills the pointer.
  Panic exit: **Backspace+Escape+Enter**.
- **`nz(mao)`** (xkeyboard-config) is US Latin plus
  `RAlt + a e i o u → ā ē ī ō ū` (with Shift for capitals), and
  **Shift+Right Option = Compose** for Omarchy's emoji/text shortcuts (Caps is
  Ctrl now, so Omarchy's usual Shift+Caps compose goes away).
  Bootstrap sets it through Omarchy's own `typing_setup.save_keyboard(["nz:mao"])`.
  That's the same code path as *Setup › Keyboard*: it writes
  `~/.config/omarchy/keyboard-layouts`, reloads Hyprland, and aligns fcitx5's
  layout so the two don't fight.
- Omarchy already handles layouts where Right Alt types characters. If you turn
  on dictation, push-to-talk on Right Option only starts after a long press
  held on its own, so macrons aren't affected.

### 3.2 What I checked

- `keyd/default.conf` vs `karabiner.json`: all 23 key remaps and every enabled
  SpaceFN rule match (script).
- XKB `us(colemak_dh)` also matches your mapping exactly. That's the fallback if
  keyd ever disappoints.

### 3.3 Alternatives rejected

| Option | Why not |
|---|---|
| XKB `colemak_dh` system-wide | Remaps the Dygma a second time. Not in Omarchy's pickers. Still needs keyd for SpaceFN. |
| kanata (shared config with macOS) | Not in the aarch64 repos and AUR `kanata-bin` is x86-only. mise could build it (`cargo:kanata`) later if you want one config file for both OSes. |
| Compose-key macrons (`compose:ralt`, rev 1) | Two-step (RAlt, -, a). `nz(mao)` is one chord, like macOS. |

### 3.4 Remaining gap: the disk-unlock screen

It runs before keyd starts, so the built-in keyboard is QWERTY there. Type it
by keycaps, or with the Raise. A later experiment can put keyd in the boot
image (an mkinitcpio hook starting keyd before the `omarchy-splash` hook, then
rebuilding with `sudo omarchy-mac-boot-update`). Only try that once everything
else works.

### 3.5 Keyboard checklist (day 1)

- [ ] `sudo keyd monitor`: built-in = `05ac:…`; the Raise isn't remapped
- [ ] Type in Ghostty, Zen, Chrome, Files (GTK), Obsidian (Electron)
- [ ] SpaceFN: digits, F-keys, arrows, Home/End, PgUp/PgDn, Esc, Enter, `\`
- [ ] Caps = Ctrl, including `Ctrl+Space` (tmux prefix area)
- [ ] `RightOpt+a` → ā, `RightOpt+Shift+a` → Ā, all five vowels, in Zen + Ghostty + Obsidian
- [ ] `Shift+RightOpt`, then Omarchy's compose sequences still work
- [ ] Lock screen and login screen accept the password
- [ ] After suspend/resume: still Colemak-DH

---

## 4. Keybindings: stock Omarchy + one addition

**Decision (rev 3):** use Omarchy's own keybindings. They already follow
Windows/Linux conventions, which matches the PC you use all day. The only
addition is **Super+Shift+S = screenshot** (Windows' Snipping Tool key), because
the MacBook has no Print Screen key. The earlier macOS translation layer
(`mac_keys.lua`) has been dropped.

On the MacBook keyboard: **Super = Cmd**, **Alt = Option**, **Ctrl = Caps
Lock** (keyd) or the Control key.

### 4.1 The addition

`omarchy/hypr/bindings.lua`:

```lua
o.rebind("SUPER + SHIFT + S", "Screenshot", "omarchy-capture-screenshot")
```

This is the same command Omarchy puts on Print Screen and Super+Ctrl+Alt+C. It
works like Win+Shift+S: drag a region, click a window, or click empty space for
the whole monitor. The shot is copied to the clipboard and saved to
`~/Pictures/Screenshots`, and the notification offers Open/Edit (the editor
does arrows, text, redaction and OCR). It replaces Omarchy's **Google Maps**
web-app shortcut on that key; Maps is still in the app launcher.

`omarchy/hypr/check.lua` loads Omarchy's real binding files plus your
`bindings.lua` against a fake Hyprland. It reports exactly one replaced default
(Google Maps) and no new chords with two bindings. Rerun it after big Omarchy
updates.

### 4.2 Stock keys worth knowing (Windows equivalent in brackets)

| Keys | Action |
|---|---|
| Super+Space | Omarchy menu: apps, settings, everything (Start menu) |
| Super+Return / Super+Shift+Return | Terminal / browser |
| Alt+Tab / Alt+Shift+Tab | Next / previous window (Alt+Tab) |
| Super+W | Close window (Alt+F4) |
| Super+arrows / Super+Shift+arrows | Focus / move window in that direction |
| Super+1–9 / Super+Shift+1–9 | Go to / move window to workspace N |
| Super+Tab / Super+Shift+Tab | Next / previous workspace |
| Super+Ctrl+Tab | Back to the workspace you were just on |
| Three-finger swipe left/right | Previous / next workspace |
| Super+F / Super+M | Full screen / minimize to dock |
| Super+C / V | Copy / paste **in any app, terminals included** (so Cmd+C/V still work) |
| Super+X / A | Cut / select all in apps (in a terminal they send Ctrl+X / Ctrl+A) |
| Super+Ctrl+V | Clipboard history (Win+V) |
| Super+Ctrl+E | Emoji (Win+.) |
| Super+Ctrl+L | Lock (Win+L) |
| Super+Ctrl+C | Capture menu: screenshot, recording, colour picker, OCR |
| Super+Shift+S | **Screenshot (added)** (Win+Shift+S) |
| Super+Shift+F | Files (Win+E) |
| Super+Shift+T | Activity / btop (Ctrl+Shift+Esc) |
| Super+K | List every keybinding |

Inside apps everything is the normal Linux/Windows set: Ctrl+C/V/Z/S/T/W/F/L,
Ctrl+Tab, Ctrl+1–9 for tab N, **Ctrl+←/→ to move by word**, Ctrl+Backspace,
Home/End (Fn+←/→ or SpaceFN), Ctrl+click to open a link in a new tab.
Terminals use Ctrl+Shift+C/V, or Omarchy's Super+C/V.

### 4.3 Checks (VM, then the Mac)

- [ ] `hyprctl configerrors` is empty after bootstrap
- [ ] Super+Shift+S: region, window and full-screen captures; the image pastes into Obsidian/Zen
- [ ] Super+C/V in Ghostty and Zen; Ctrl+C still interrupts in Ghostty
- [ ] Ctrl+←/→ word jumps with Caps as Ctrl, including Caps+SpaceFN arrows

## 5. Software

### 5.1 Package managers: who does what

- **Hyprland is the window manager, not a package manager.** It draws windows
  and handles keys, nothing else.
- **Omarchy = Arch Linux** (Arch Linux **ARM** on a Mac), so the system package
  manager is **pacman**. On top of it Omarchy ships:
  - **yay**: the "other package manager" you heard about. It installs from
    the **AUR** (community build recipes compiled on your machine) and wraps
    pacman. Omarchy's own commands are `omarchy pkg add <pkg>` (pacman) and
    `omarchy pkg aur add <pkg>` (yay), also in the menu under *Install*.
  - **mise** (preinstalled): per-tool version manager for dev tools and
    language runtimes. This is the piece that gives you **"a text file of my
    tools, pinned until I move them"**.
  - Flatpak is optional (`omarchy-install-flatpak`), but many Flathub apps are
    x86-only, so it's not used in this plan.

**Where to get a new tool (decided 2026-12-30, both machines).** Use the first that fits:

1. **mise**, when its exact version matters to a project (`shared/mise/config.toml`).
2. **pacman, the distro's own repos.**
3. **pacman, Omarchy's repo.** Already there on the Mac. On Oberon it is last in
   `/etc/pacman.conf`, so Oberon's versions win when both have a package.
4. **Flathub**, for desktop apps, preferring ones marked verified. x86 only in practice.
5. **AUR**, only as a one-off after reading the recipe together. Anyone can publish there, so
   Oberon has no AUR helper.

Keep each tool in one place, and add it to a list here before installing it. `pkg-drift.sh` in
`omarchy/` and `cachyos/` shows what was missed.

### 5.2 Pinning and stability

| Layer | File | How versions behave |
|---|---|---|
| System + apps (pacman) | `shared/packages/arch.txt`, `packages/pacman.txt` | No per-package pins (Arch is rolling), **but** Omarchy's *stable* channel points at a **frozen snapshot** of Arch Linux ARM (`arm-stable-mirror.omarchy.org`). Today that's **20 Oct 2026**: ~4,400 of ~13,000 packages are older than live (e.g. Hyprland 0.56.2 vs 0.57.2, Firefox 158 vs 161). Nothing changes until you run `omarchy update`, which **takes a snapper snapshot** first. If an update breaks something, boot the snapshot from the boot menu. |
| Dev tools (mise) | `shared/mise/config.toml` + `mise.lock` | **Exact versions + checksums.** `omarchy update` runs `mise up`, which leaves exact pins alone. Move a tool deliberately with `mise up --bump <tool>`. Commit both files. |
| AUR (yay) | `packages/aur.txt` | **Not pinned**: rebuilt when upstream moves during `omarchy update`. That's why day one has none; the 3 optional ones are in `aur-later.txt`. |

The Mac manual says Mac updates come from "the live Arch Linux ARM mirrors",
but Omarchy's shipped Apple pacman config points at the stable snapshot. On the
installed machine, `cat /etc/pacman.d/mirrorlist` shows which one you're on.

`omarchy/pkg-drift.sh` compares what's installed with the text files: things
installed by hand, list entries not installed, missing or outdated mise tools.

### 5.3 Availability (checked against the real aarch64 repos)

Everything you have installed via Homebrew, your three Nix flakes, `cargo
install`, `uv tool` and `/Applications` was checked:

**pacman, day one (51, `pacman.txt`):** keyd, stow, ghostty, helix, nushell,
fish, zellij, yazi, delta, gitui, gh, gitleaks, mosh, pass, azure-cli, opencode,
codex, gemini-cli, dust, lsd, tokei, entr, fx, glow, presenterm, ttyper, typst,
typstyle, uutils-coreutils, rustup, lua/yaml/markdown-oxide/taplo/ccls/clang
LSPs, stylua, vale, sqlfluff, ruff, pyright, ncspot, wiremix, EasyEffects and
its LSP equalizer plugin, Chawan, Zen (+ widevine), Martian Mono Nerd Font.

**pacman, later (14, `pacman-later.txt`):** the other four Nerd Fonts (~2.3 GB
installed), WezTerm, Alacritty, Zed, VS Code, Emacs, calibre, Moonlight,
spotify-player, mermaid-cli, duckdb.

The split came out of the Try Omarchy rehearsal, where the full install was
slow. Before adding EasyEffects, measured against the edge repos, day one
downloads **~0.9 GB (3.4 GB installed)**. That's down from 2.5 GB (9.4 GB), and
nothing is lost. Packages are never reinstalled: `omarchy pkg add` skips
anything Omarchy already ships. Omarchy itself already installs bat, eza, fd, fzf, ripgrep, zoxide,
lazygit, gum, tmux, neovim, starship, fastfetch, tldr, uv, Docker, Obsidian and
LibreOffice. I also checked the real **file lists**: nothing in `pacman.txt`
clashes with Omarchy's packages. (`tealdeer` was dropped because it and
Omarchy's `tldr` both own `/usr/bin/tldr`, which would abort pacman.)

**Gaps in Arch Linux ARM's repos** (x86 Arch has them, ARM doesn't): deno,
pandoc, tinymist, harper, rust-analyzer, ghc/racket and more. All of these are
in **`shared/mise/config.toml`** instead, pinned. `mise lock --platform linux-arm64`
(run from this Mac) resolved the original **31**:

- 21 prebuilt linux-arm64 downloads with checksums (versions then): node 22.23.3, go 1.27.2,
  bun, deno, pandoc, carapace, tinymist, harper-ls, ghcup, quarto, PowerShell,
  kepubify, databricks CLI, exercism, topiary, vale-ls, mods, slides, nufmt,
  bookokrat, pyrefly
- source builds, only what your Helix config uses: cargo
  (simple-completion-language-server), go (sqls, gopls), npm (prettierd,
  ansible-language-server, basedpyright), PyPI via uv (sqlfmt, gitingest,
  ocrmypdf, ty). gcalcli was dropped: it failed to install in the VM and isn't
  needed (add back with `mise use -g pipx:gcalcli@4.5.1`).

Terminal-browser was later added through mise using the pinned upstream ARM64
release. The AUR package was behind the upstream release when checked.

`ty` moved from pacman to mise after Arch Linux ARM dropped it from its live
repos; the Try Omarchy rehearsal (edge channel) caught it. The bootstrap now
skips and reports any listed package the repos no longer carry, instead of
aborting.

Dropped from mise because nothing in your dotfiles uses them and each is a
slow Rust compile: wiki-tui, speedtest-rs, bk, porsmo. Add one back with
`mise use -g cargo:<name>@<version>`.

**AUR, later (3, `aur-later.txt`):** sc-im, gtypist, mprocs (their PKGBUILDs
list aarch64; each compiles from source).

**Apps:**

| macOS | On Omarchy |
|---|---|
| Karabiner | keyd |
| Magnet | Hyprland tiling (Super+arrows) |
| Amphetamine / Caffeine | Omarchy's idle toggle |
| Zen, Brave | **Zen** is the default browser (day one), with DRM via the system Widevine (bootstrap adds the prefs + `MOZ_GMP_PATH`; test it). **Chrome** comes with Omarchy, bundles its own Widevine, and runs Omarchy's web apps (WhatsApp, Spotify, Zoom), which need a Chromium browser. Brave dropped (Chrome covers it). |
| Ghostty, WezTerm, Alacritty, Zed, VS Code, Obsidian, LibreOffice, calibre, Moonlight | native aarch64 packages |
| Spotify | Web player, or ncspot. Bootstrap packages the pinned upstream ARM64 ncspot build for browser OAuth because the system repo ships the older password-based client. |
| WhatsApp, Zoom | Omarchy web apps (default). No arm64 Zoom client. |
| Steam | `omarchy-install-gaming-steam` (native Steam through FEX). Test your games and watch the 8 GB. |
| SoundSource | wiremix (per-app volume) + easyeffects (EQ) |
| ical-buddy | Skipped for now (gcalcli failed in the VM; `mise use -g pipx:gcalcli@4.5.1` to retry) |
| git-credential-manager | x86-only. Use `gh auth setup-git` |
| Bazecor | No Linux arm64 build. Not needed (keymap lives in the Raise). |
| DisplayLink | Not needed: the monitor runs straight off USB-C (§1.1). AUR `evdi-dkms` + `displaylink` stay commented out |
| Citrix, Outlook, Teams | Not needed on Linux (your call) |
| Dropped with Nix | `nil` (Nix LSP), Nix itself. `racket` was already commented out in your flake. `steel` could be `cargo:steel-interpreter` if you want it. |

Your own tools (`~/Work-Scripts`, `uv tool` installs like databricks-repl and
pykatas) come over with your repos. Re-install them with `uv tool install`.

### 5.4 Shell PATH for mise

Omarchy's bash setup already puts mise's shims on PATH. Ghostty starts
**nushell**, so add this to your nu config (Linux only):

```nu
$env.PATH = ($env.PATH | prepend ($env.HOME | path join ".local/share/mise/shims"))
```

---

## 6. First boot: `omarchy/bootstrap.sh`

Run once after first login (safe to re-run, and each step can be skipped with
`SKIP_<NAME>=1`):

| Step | Does |
|---|---|
| *(check)* | Stops if the package lists are >24 h old and tells you to run `omarchy update` (stale lists → 404s) |
| KEYBOARD | Installs keyd, detects the internal keyboard id, writes `/etc/keyd/default.conf` |
| LAYOUT | `nz:mao` through Omarchy's keyboard code (Hyprland + fcitx5 in sync) |
| PACKAGES | `omarchy pkg add` the day-one pacman list (skips anything the repos dropped) |
| *(later)* | `bootstrap.sh later` installs `pacman-later.txt` + `aur-later.txt` |
| APPS | Zen (default browser + Widevine/DRM setup), Ghostty. Steam only with `INSTALL_STEAM=1` |
| WEBAPPS | Anything in `packages/webapps.tsv` (empty by default) |
| MISE | `rustup default stable`, installs `config.toml` + `mise.lock`, runs `mise install` |
| DOTFILES | `stow` your cross-platform dotfiles (backs up Omarchy's copies), installs Ghostty `linux.conf` |
| HYPR | Installs `input.lua` (touchpad) and `bindings.lua` (Super+Shift+S), reloads and prints any config errors |
| BASH | Appends a marked vi-mode block to `~/.bashrc`: `set -o vi`, Omarchy's arrow-key history search + Tab cycling kept in vi mode, no Esc lag, bar/block cursor shows insert/normal |

Step-by-step commands are in **`RUNSHEET.md`**: clone the (public) plan repo to
`~/omarchy-move-plan` and run `bash ~/omarchy-move-plan/omarchy/bootstrap.sh`. Your public dotfiles repo
(`main`) is cloned to `~/Dotfiles` automatically for stow.

**Rehearse in a VM:** *Try Omarchy* (`github.com/omacom/try-omarchy`) runs on
Apple Silicon. Run the bootstrap there twice. The keyd id will be the VM's
keyboard, not `05ac:…`, so set it by hand.

Validation done so far, from this Mac:
- `bash -n` + shellcheck pass on both scripts
- `luac` parses every Lua file
- the binding harness runs cleanly against Omarchy's binding files
- mise lock resolves for linux-arm64
- all pacman names exist, with no file conflicts
- keyd config matches Karabiner

**Not yet run on Omarchy.**

---

## 7. Prep on macOS

1. **Backups:** no Time Machine. Copy off-machine: `~/.ssh`, `~/.gnupg`,
   `~/.password-store`, `~/Work-Scripts`, `~/Bash-Scripts`, `~/Documents`,
   `~/Calibre Library`, `~/Training`, `~/Software`, `~/.azure`,
   `~/.databrickscfg`. macOS can't read the Omarchy disk; move data with git,
   LocalSend, or an exFAT drive.
2. **Repos:** `omarchy/` lives in `micke754/omarchy-move-plan` (public).
   Linux dotfile changes go on `micke754/dotfiles` **`main`**, which bootstrap
   clones for stow. Fix there before installing: `tmux/.config/tmux/tmux.conf`
   sets `default-shell ~/.nix-profile/bin/nu`, which should become
   `/usr/bin/nu`.
   - In Ghostty add `config-file = ?linux.conf`.
   - In WezTerm, the `SUPER` +/- font-size binds clash with Omarchy's Super+= / Super+- window resize; on Linux use WezTerm's default Ctrl+= / Ctrl+-.
   - Optionally commit the `nushell` PATH line (§5.4).
3. Done: `nix-collect-garbage` (Nix store 88 → 64 GB). Removing Nix from macOS
   entirely would free another 64 GB, but it isn't needed.
4. Know your macOS admin password for Recovery. Decide on the Omarchy
   password, and how you'll type it on QWERTY.

## 8. After bootstrap

- Checklists §3.5 and §4.3
- `omarchy-install-service-tailscale`, then `gh auth login && gh auth setup-git`,
  `az login`, `databricks auth login`
- Restore SSH/GPG keys and the password store
- Later, when you want it: `omarchy-install-gaming-steam`. The first launch downloads the Steam client + the x86 layer (a few GB); then install and test Hollow Knight / Silksong / Celeste (~15 GB)
- Learn dual boot: shut down, **hold power**, choose macOS or Omarchy

## 9. Phases

| Phase | Where | Done when |
|---|---|---|
| 0 Prep | macOS | Keys/files copied off; plan repo pushed; tmux fix pushed to dotfiles `main` |
| 1 Rehearse | Try Omarchy VM | bootstrap clean twice; §4.3 passes |
| 2 Install | Installer → Recovery → first boot | Logged in |
| 3 Bootstrap | Omarchy | §3.5 + §4.3 pass on real hardware |
| 4 Live in it | Omarchy | A week of daily use; add any bindings you miss to `bindings.lua` |
| 5 Refine | Omarchy | Optional: keyd at disk unlock, kanata |

## 10. Decisions

- Keybindings: stock Omarchy + Super+Shift+S screenshot; Super+1–9 workspaces;
  Super+Return terminal.
- Disk: **180 GB** for Omarchy (type it into the installer's size field).
  Estimated use ~80–100 GB: system + packages ~25–30, mise/Rust ~8–10,
  update snapshots ~10–20, your files ~15, Steam + 3 games ~20 later.
- Dotfiles: Linux files go on **`main`**.
- Steam: later, via `omarchy-install-gaming-steam` (bootstrap skips it unless
  `INSTALL_STEAM=1`).

No open questions. Next step: §7 prep, then the Try Omarchy rehearsal.

## 11. Oberon: the PS5 on CachyOS

The research is in `docs/ps5-cachyos-bootstrap.md`. Decisions made while building `cachyos/`:

- **Omarchy's desktop, not its package.** The package pulls in Limine, changes the initramfs and
  blocks `pacman -Syu`, and the PS5 boots its own kernel through the jailbreak. So
  `cachyos/omarchy/install.sh` downloads the signed package, unpacks it to `/opt/omarchy` and
  loads the shell, themes and Hyprland modules from there. An earlier version copied the look and
  keys onto Waybar, fuzzel and mako, which had no themes and needed its own menus.
- **What the unpacked copy leaves out.** Every command that updates or installs packages, or
  changes boot, drives, logins or system files. `cachyos/omarchy/bin/` replaces the ones that
  touch the screen. The installer stops if a new Omarchy version has another command that can
  turn the screen off.
- **The codec in the Bluetooth panel.** `install.sh` patches Omarchy's panel to show the codec
  PipeWire reports for a connected device. If a new version doesn't fit the patch, the
  installer warns and the panel stays as Omarchy made it.
- **Omarchy's build of Quickshell.** Arch's is built against another Qt than the one it runs
  with, and warns that it may crash. `extra` comes before Omarchy's repo in pacman, so a newer
  Arch version could replace it. `pkg-drift.sh` reports that and bootstrap puts it back.
- **hyprlock stays the lock screen.** It is known to unlock with the real password here. Only its
  colours come from the theme. The shell decides when to lock, so its Stay Awake switch works.
- **KDE shares the theme.** Plasma and Hyprland's KDE apps read the same `kdeglobals`, so a
  separate look for each doesn't work. A theme hook installs Omarchy's Qt colours as a KDE
  colour scheme and applies it.
- **Kernel guard.** A pacman hook, `cachyos/pacman/ps5-boot-guard.hook`, stops any install of
  another kernel, a bootloader or the `omarchy` package, and any removal of `linux-ps5`. It
  covers every tool that uses pacman. Omarchy's repo contains all three.
- **Omarchy's repo on newer libraries.** Omarchy builds against its own snapshot of Arch, and
  Oberon is newer. If one of its apps stops starting after an update, suspect this first.
- **Session files beside the image's own.** The PS5 updater patches `ps5-tty-session.sh`, so
  ours is a separate `/etc/profile.d` file that sorts before it.
- **Hyprland by default (from 31 Dec 2026).** KDE was the default while Hyprland was new. None of
  KDE's desktop runs behind Hyprland. The one KDE program that does is KDE Connect, for the phone.
- **KDE after any failure.** The hook writes `plasma` as the next session before it starts
  Hyprland, so a crash lands in KDE. It also applies the default on each boot, because the
  image otherwise returns to Gaming Mode after a shutdown from KDE.
- **tty1 marked as graphical.** With an SSH login open during a switch, logind made SSH the
  main session, and KDE asked for a password to use Wi-Fi.
- **Notifications.** mako registered itself for D-Bus activation and took over KDE's
  notifications. A user-level D-Bus file points the name back at Plasma. In Hyprland the shell
  takes the name when it starts.
- **8-bit sRGB, no VRR, screen never switched off.** The PS5's HDMI chip blanks on HDR, wide
  gamut and 10-bit signals. Idle only locks.
- **Dimming in software.** The ViewSonic doesn't answer DDC/CI brightness commands through the
  PS5's HDMI chip (`ddcutil detect`: "DDC communication failed"). `hyprsunset` changes the
  GPU's colour matrix instead, and the kernel reported the exact values it set.
- **A keyring without a password.** Hyprland had no place for apps to save sign-ins, and T3
  Code refused to connect ("Desktop secure storage is unavailable"). Oberon now has Omarchy's
  setup: `gnome-keyring` with a default keyring that is always unlocked, because autologin
  has no password to unlock it with. The Mac's disk is encrypted and Oberon's isn't, so
  whoever has Oberon's disk can read the sign-ins saved there.
- **`sudo` asks for a password.** The image allows everything without one, so any agent could
  become root. Desktop switching and warm reboot are exempt, by exact argument
  (`cachyos/session/sudoers`). The image's `steamos-session-select` is refused instead of
  exempt, because as root it changes the owner of a file that the user can replace with a
  link. Ours takes its place on the PATH, and the login hook covers a Gaming Mode crash.
  This stops accidents and careless agents, not code that waits to steal the password.
- **SSH and firewall settings that undo themselves.** `cachyos/security/lockdown.sh` turns them on
  for 10 minutes, and only keeps them from a new SSH login that used a key. SSH is the way back
  from a black screen, so a lock-out would cost a trip through the jailbreak. The rules use
  their own nftables table and never flush the others, which would delete Docker's.
- **Tests for Omarchy updates.** `tests/cachyos-omarchy.sh` builds the copy in a temporary folder
  and looks for commands that are called but missing, edits that no longer fit, and settings
  Hyprland rejects. `tests/cachyos-security.sh` tries the firewall and SSH rules in a private
  network. Neither changes the machine.
- **A shortcut that survives a broken config.** Hyprland stops reading its settings at the first
  error, which would leave no keys at all. Ctrl+Alt+T is set before Omarchy's files load.
- **`earlyoom` instead of `systemd-oomd`.** PS5 users report full freezes when memory runs out, and
  a freeze here can cost a trip through the jailbreak. systemd-oomd closes whole groups, and T3 Code
  with all its agents is one group. earlyoom closes one program: the local model, then the biggest.
  Checked with dry runs only, not with a full memory.
- **128 KB read-ahead on USB disks.** Linux sets read-ahead to twice the transfer size a disk
  reports. The Samsung T7 reports 32 MB, so Linux read up to 64 MB around each memory-mapped read.
  On 1 Jan 2027, 20 reads of 4 KB from a game file pulled in 1,639 MB and took 78 ms each (median).
  At 128 KB they pulled in 2 MB and took 0.7 ms, and one long read still ran at 890 MB/s. Hogwarts
  Legacy hitched when its world loaded, and froze Oberon the day before. With 128 KB it ran for
  40 minutes without a freeze, and the hitches were much better. Memory is still tight: free swap
  fell to 128 MB of 7.2 GB. On Medium, and with the overflow file below, Hogsmeade loaded too. That is
  the scene that had frozen Oberon. Several things changed at once, so the cause isn't proven.
- **8 GB overflow file on the disk.** The image's swap is zram, which is compressed but lives in the
  same memory. Hogwarts Legacy filled all but 128 MB of it on 1 Jan 2027. `/swapfile` has a lower
  priority, so it is only used once zram is full. Parts of open programs can end up in it and stay
  on the disk, which isn't encrypted. Only root can read the file. Not tested with a full zram yet.
- **Our own fan service.** The image sets a very quiet curve at startup: 2% at 55 °C, 12% at 65 °C,
  26% at 75 °C. The PS5 Hardware app puts your own curve back, but only once it is opened, and it
  needs a password. On 30 Dec 2026 Oberon got hot on the lock screen that way. `oberon-fan` sets
  the app's saved curve at startup, after sleep, and whenever the image's service runs. The kernel
  does the regulating, so no program has to keep running. Tested by putting the quiet curve back:
  the fan sat at 2% while the idle chip warmed from 45 to 49 °C in 35 seconds. Our service took it
  to 25%. Not tested yet: a restart and sleep.
- **512 MB kept for graphics.** Graphics borrows normal memory when it needs more, so the image's
  2 GB mostly sat aside. Since 31 Dec 2026 Linux has 14.1 GB, up from 12.6 GB. That leaves more
  room for programs, not for bigger models: `ttm.pages_limit=3145728` still caps borrowing at
  12 GB. The PS5 loader reads the size, so only a full start applies it.
- **All 40 graphics units.** The PS5 ships with 4 of them turned off, and these may be faulty on
  some consoles, so test each one. On Oberon about four hours of near-constant AI work on
  31 Dec 2026 gave no graphics errors and at most 68 °C. One model went from about 36 to 38 tokens
  a second. Hogwarts Legacy ran for about 50 minutes on
  1 Jan 2027 with no graphics errors in the kernel log.
- **Qwen 3.5 9B as the local model.** Memory decides it: 14 GB, shared by programs and graphics.
  Qwen 4 exists in one open size, 35B-A3B, which needs 21 GB or more. Qwen 3.5 9B (4-bit) takes
  6 GB. Measured here on 30 Dec 2026 with stock `llama-cpp` on Vulkan: 48 to 53 tokens a second, 460
  to 480 when reading, 10 to 15 seconds to load, 72 °C, about 3 GB left with T3 Code open and
  dictation loaded. Pi fixed two small bugs with it in 19 seconds. It is good for small edits,
  shell commands and private text, not for large changes: use Claude or Codex for those.
- **llama.cpp as a user service, not Omarchy's `omarchy models`.** That one needs Podman, and
  Oberon has Docker. The context stays at 24K because people with the same graphics chip report
  hangs above 28K. The model is the first thing Linux stops if memory runs out.
- **Superwhisper offline, in its small version.** The full offline models would take 2 GB more
  beside the local model. Omarchy's installer script is one of the commands left out of
  `/opt/omarchy`, so bootstrap repeats its steps.
- **A small panel instead of btop.** The CPU and RAM widget opens its own panel, drawn by the shell
  in the current theme. Its memory figures leave out libraries that programs share, so they are
  lower than btop's. The GPU row's memory adds the GPU's reserved 512 MB to what it borrows from
  normal memory, so it overlaps the Memory row and is higher than "Graphics and local AI", which
  counts only the borrowed part.
- **No `docker` group.** Membership is root without a password. Use `sudo docker`.
- **KDE turns Bluetooth on at login.** By default KDE restores the adapter's last state. It had
  saved "off" and appears to have reapplied it at each login, which left Bluetooth off in
  Hyprland too. Bootstrap sets `launchState=enable` in `bluedevilglobalrc`.
- **Bluetooth audio ignores session changes.** WirePlumber restarts its Bluetooth part whenever
  the login session changes. After switching to KDE and back within 20 seconds it logged
  "Address already in use", and earbuds connected without an audio output.
  `cachyos/wireplumber/50-bluetooth-session.conf` turns that off, as Oberon has one user.
- **Sound follows the source's sample rate.** PipeWire converted everything to 48 kHz. It may now
  also use 44.1 and 96 kHz, and the GSX 1200 Pro played all three in 24-bit stereo. Forcing
  96 kHz would only add a conversion. The DAC starts in "2.0 HD", because its 7.1 mode stops at
  16-bit, 48 kHz. ncspot can't play Spotify Lossless: Spotify told librespot's developers not
  to work around its copy protection (librespot issue 1583).

## 12. pi400: the home server

- **Raspberry Pi OS Lite, not Omarchy.** Nobody sees its desktop, and Omarchy's installer needs a
  screen. Lite uses about 200 MB of the 4 GB of memory.
- **Wired, beside the main Deco.** The upstairs Deco reaches the main one over Wi-Fi. If that link
  drops, everything downstairs still has DNS.
- **Tailscale takes no DNS from the network it joins** (`--accept-dns=false`), because the Pi is
  the DNS server.
- **Pi-hole answers every network, not only the home one.** Tailscale devices use other addresses,
  and the default ignores them. That is safe only while the router forwards nothing to port 53.
- **The Pi-hole button changes one connection, not the whole computer.** Omarchy's own DNS setting
  applies to every network, and the Pi can't be reached from other places. On the MacBook the panel
  is a copy of Omarchy's, because updates overwrite the original.
- **Tailscale gives Pi-hole to devices that leave home.** One nameserver in its admin console covers
  them all. Oberon stays home, so it asks the Pi directly and ignores Tailscale's DNS.
- **Quad9 answers what Pi-hole doesn't block.** It refuses known malicious sites. It took 21 ms
  from here against 8 ms for the ISP, and Pi-hole remembers repeat lookups.
- **The installer is pinned, Pi-hole itself isn't.** Bootstrap checks the installer's commit. The
  installer then downloads the newest release of each part.
- **Not yet built.** PS5 payload files and Forgejo. Forgejo waits for a USB SSD and a backup,
  because the microSD card would hold the only copy of issues and pull requests.

## Sources

- Omarchy: `default/hypr/bindings/*.lua`, `helpers.lua`, `keyboard.lua`,
  `input.lua`, `default/input-methods/typing_setup.py`,
  `bin/omarchy-update{,-mise}`, `manual/{30-updates,31-dotfiles,34-keyboard-mouse-trackpad,44-mac-support}.md`,
  `docs/{update-process,input-methods}.md`, `install/omarchy-*.packages`,
  `default/pacman/aarch64-apple/*`
- Mac: `omarchy-mac-pkgs/mac-manual/content/{03-updates,06-keyboard,12-hardware}.md`,
  `omarchy-mac-installer/README.md`
- Package data: `pkgs.omarchy.org/stable/aarch64/omarchy.{db,files}`,
  `arm-stable-mirror.omarchy.org/aarch64/{core,extra,alarm}.{db,files}`,
  live `mirror.archlinuxarm.org` (for the snapshot comparison), AUR RPC + PKGBUILDs
- mise: `registry/`, `docs/cli/upgrade.md`, `docs/dev-tools/{mise-lock,backends/*}.md`,
  `mise lock --platform linux-arm64`
- Ghostty `src/config/Config.zig` (Linux default keybinds); xkeyboard-config
  `symbols/{us,nz}`; keyd `docs/keyd.scdoc`
- This Mac: `karabiner.json`, Magnet prefs (Ctrl+Opt shortcuts),
  `com.apple.symbolichotkeys` (Ctrl+←/→ Spaces on), flakes, brew, `~/.cargo/bin`,
  `uv tool list`, dotfiles
