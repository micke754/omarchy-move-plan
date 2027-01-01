# Runsheet: Omarchy on the MacBook Air

Follow top to bottom. Tick boxes as you go. Details live in `PLAN.md`.

**Keys before keyd is set up (Recovery, first boot, disk unlock, the first commands):**
the built-in keyboard is plain **QWERTY**. Type passwords and commands by
**reading the letters on the keycaps**, or plug in the **Dygma Raise** and type
normally. This includes your macOS password in Recovery.

---

## Part A: Before you start (5 min)

- [ ] Plan repo public on GitHub (`micke754/omarchy-move-plan`)
- [ ] In `micke754/dotfiles` on **main**, fix tmux's shell (the Nix path won't exist):
  `tmux/.config/tmux/tmux.conf`, line 5:
  ```
  set -g default-shell /usr/bin/nu
  ```
  Commit and push.
- [ ] Copy off the Mac (USB stick / cloud): `~/.ssh`, `~/.gnupg`,
  `~/.password-store`, `~/.azure`, `~/.databrickscfg`, plus any files not in git
  (`~/Work-Scripts`, `~/Bash-Scripts`, `~/Documents`, `~/Training`, `~/Software`)
- [ ] Charger plugged in; Dygma Raise nearby

---

## Part B: Rehearsal in a VM (1–2 h, mostly waiting)

The VM runs on the Mac, so **Karabiner already gives you Colemak-DH there**.
keyd isn't needed in the VM; the bootstrap skips it and says so.

### B1. Install Try Omarchy
- [ ] Download the latest `.dmg` from https://github.com/omacom/try-omarchy/releases
- [ ] Drag **Try Omarchy** to Applications, open it
- [ ] Optional: grant **Accessibility** (lets Cmd+Space reach Omarchy)
- [ ] **Launch Omarchy** (downloads ~3 GB; needs ~15 GB free; the VM gets 4 GB RAM)

### B2. First boot of the VM
- [ ] Keyboard: **English (US)**
- [ ] Time zone, username, password (any; it's a throwaway VM)
- [ ] Wait for the desktop

### B3. Get the plan repo and run the bootstrap
Open a terminal with **Super+Return** (Cmd+Return). Switch the VM to the
**stable** channel. The real install uses stable, and edge currently fails
`omarchy update` with a `linux-omarchy-dtbs` file conflict.
```
omarchy channel set stable
omarchy channel current
```
That should print `stable`. Reboot if it asks. Then update (old package lists
cause 404 download errors):
```
omarchy update
```
Reboot if it asks, then:
```
git clone https://github.com/micke754/omarchy-move-plan ~/omarchy-move-plan
bash ~/omarchy-move-plan/omarchy/bootstrap.sh
```
(With the shared folder set up, skip the `git clone`.)
- [ ] Enter your password when asked
- [ ] Expect a warning: "Couldn't find the built-in Apple keyboard". Fine in the VM.
- [ ] Wait. Day one downloads ~0.9 GB, and mise compiles 3 small tools from source
- [ ] It ends with "Done" and a follow-up list

### B4. Check it worked
```
hyprctl configerrors
mise ls --missing
bash ~/omarchy-move-plan/omarchy/pkg-drift.sh
```
- [ ] `configerrors` prints no errors
- [ ] `mise ls --missing` prints nothing
- [ ] **Super+Shift+S**: drag a region; paste it into Zen or Obsidian
- [ ] **Right Option + a** → ā (try ē ī ō ū and Shift for capitals)
- [ ] Super+C / Super+V copy and paste in Ghostty and Zen
- [ ] DRM: log out and back in, then play something DRM-protected (e.g. a Spotify web-player track) in **Zen**; Chrome should work regardless
- [ ] Ctrl+←/→ jump by word in a text field
- [ ] New bash terminal: Esc → block cursor (normal mode), `i` → bar cursor; ↑ still searches history by what you've typed
- [ ] Run the bootstrap **a second time**: it should finish cleanly with nothing new to do

### B5. If something failed
- On the Mac: fix the file in `~/Documents/omarchy-move-plan`, then commit and push
- In the VM:
  ```
  git -C ~/omarchy-move-plan pull
  bash ~/omarchy-move-plan/omarchy/bootstrap.sh
  ```
- Repeat until B4 is all ticked

### B6. Clean up
- [ ] In the VM: **Setup → Try Omarchy Settings → Shut Down → Manage VMs → delete**
- [ ] **Empty the Mac's Trash** (the VM disk goes there)
- Note: Try Omarchy starts on *edge*; B3 switches it to *stable* to match the
  real install. It still uses the generic ARM package set and its own kernel,
  not the Mac ones.

---

## Part C: Real install (about 1 h)

### C1. Installer (in macOS)
- [ ] Plugged in, lid open, other apps closed
- [ ] In Terminal:
  ```
  brew install omacom/mac/omarchy
  ```
  (A Homebrew "postflight" deprecation warning is expected.)
- [ ] The app opens and checks the Mac (MacBook Air M1 = supported)
- [ ] **Plan screen:** set the Omarchy size to **180** GB; channel **Stable** (default)
- [ ] Leave disk encryption **on**
- [ ] Tick "I have a current backup and approve the disk layout/resize above"
- [ ] **Install** → enter your macOS admin name + password → allow the helper if macOS asks
- [ ] Wait for "first stage done". **Don't force-quit during "Preparing disk space"**,
  even if it looks stuck.

### C2. Finish setup in Recovery (QWERTY! no Karabiner here)
- [ ] Shut down the Mac
- [ ] **Hold the power button** until "Loading startup options" appears
- [ ] Choose **Omarchy** → **Continue**
- [ ] Enter your **macOS password by reading the keycaps**, or use the Raise
- [ ] Create the **recovery account**: username + password.
  **Write both down** and type them by keycaps.
- [ ] "Installation complete!" → **Restart**

### C3. Omarchy first boot (QWERTY)
If the Mac boots into macOS, shut down and hold power → choose Omarchy.
- [ ] Language: English
- [ ] Keyboard: **English (US)**. **Not** "Colemak" (it's not DH).
- [ ] Time zone: yours
- [ ] Username: your usual one
- [ ] Password: type by keycaps or on the Raise. This is **also the disk password,
  with no recovery key**.
- [ ] Wait for the desktop

---

## Part D: First login (1–2 h, mostly waiting)

### D1. Network
- [ ] **Super+Ctrl+N** → join Wi-Fi

### D2. Bootstrap (type the commands by keycaps, or on the Raise)
**Super+Return** (Cmd+Return) opens a terminal. Update first: old package
lists cause 404 download errors.
```
omarchy update
```
Reboot if it asks (the disk-unlock screen is QWERTY), then:
```
git clone https://github.com/micke754/omarchy-move-plan ~/omarchy-move-plan
bash ~/omarchy-move-plan/omarchy/bootstrap.sh
```
- [ ] Enter your password (still QWERTY at this point)
- [ ] After the **Keyboard** step finishes, the built-in keyboard is
  **Colemak-DH + Caps=Ctrl + SpaceFN**. Type normally from here on.
- [ ] **Panic exit** if keys go wrong: press **Backspace + Escape + Enter** together
  (stops keyd)
- [ ] Wait for "Done"

### D3. Keyboard checks
- [ ] `sudo keyd monitor`: the built-in keyboard shows `05ac:…`, and the Raise is **not** remapped (Ctrl+C to exit)
- [ ] Type a sentence in Ghostty, Zen, Files and Obsidian
- [ ] DRM: play something protected in Zen (log out/in once after bootstrap) and in Chrome
- [ ] SpaceFN: numbers, F-keys, arrows, Home/End, PgUp/PgDn, Esc, Enter, `\`
- [ ] Caps = Ctrl (Ctrl+C interrupts in Ghostty; Ctrl+←/→ jumps by word)
- [ ] Right Option + vowel → macrons; Shift+Right Option = compose key
- [ ] Super+Shift+S screenshot works
- [ ] Lock (**Super+Ctrl+L**) and unlock with your password
- [ ] Close the lid → open it: still Colemak-DH
- [ ] **Reboot.** The disk-unlock screen is **QWERTY** (keyd isn't running yet);
  type by keycaps or on the Raise

### D4. Accounts and personal files
```
gh auth login
gh auth setup-git
omarchy-install-service-tailscale
az login
databricks auth login
```
`gh auth login` answers: **GitHub.com → HTTPS → Yes → Login with a web browser**.
Copy the code, press Enter, and paste it in the browser that opens.
- [ ] Restore `~/.ssh`, then `chmod 700 ~/.ssh && chmod 600 ~/.ssh/id_*`
- [ ] `gpg --import` your keys; restore `~/.password-store`
- [ ] Re-install your own uv tools (databricks-repl, pykatas, …) with `uv tool install`

### D5. Dotfile tweaks (commit to dotfiles `main` afterwards)
- [x] Bootstrap includes Ghostty's `linux.conf` (Nushell and tmux-style shortcuts).
  Press `Ctrl+B`, release it, then press `c` for a new tab, `'` / `"` to split
  right / down, an arrow to focus a split, `o` to cycle splits, `z` to zoom,
  `n` / `p` for next / previous tab, or `x` to close the focused pane.
  Ghostty handles these before tmux. With close confirmation disabled, `x`
  closes the pane immediately, including any program running there.
  The same file slows trackpad scroll (`precision:0.45`) while preserving mouse
  wheel speed (`discrete:0.95`). After reinstall, try a few short two-finger
  strokes in a tmux pane and compare with the mouse. Reload Ghostty with
  `Ctrl+Shift+,` after making adjustments.
- [x] The stowed Nushell config puts mise's tools on PATH.
- [ ] WezTerm: use Ctrl+= / Ctrl+- for font size (Omarchy's Super+= / Super+- resize windows)

### CPU and RAM on the top bar

Bootstrap's `BAR` step restores the saved bar layout from `omarchy/bar/bar.json`
and installs `kmichaels.resources`. It leaves dock, idle and Superwhisper
settings alone. The widget reads local CPU and available-memory counters every
three seconds while visible. CPU needs two samples to show a percentage. Click
the label for a small panel: CPU, memory, and the six programs that use the most.
Point at a row to quit that program, with a second press to confirm. "More in
btop" opens the full monitor. On AMD graphics, such as Oberon's, the bar also
shows GPU load, and the panel adds its temperature, clock and memory. The Mac has
no such counters, so both stay hidden there. After changing the widget's files, run
`omarchy restart shell` to load them.

After reinstall, check the clock, world-clock cities and widget order. Check that
both resource percentages appear and clicking opens the panel. Edit the saved bar
file if you want to keep later layout changes: bootstrap restores it on each
run. To opt out, use `SKIP_BAR=1`; to hide the widget now, run
`omarchy plugin disable kmichaels.resources`.

### Desk docking and black-screen recovery

Use the direct USB-C → HDMI cable for the ViewSonic and the powered Dell D6000
for peripherals and charging. **Display first, dock second:**

1. Keep the lid open. Plug in the direct display cable and wait for the picture.
2. Plug in the dock on the other Mac port. Give its peripherals about 10 seconds
   to appear, then close the lid.
3. If the monitor stays black with both connected, **unplug only the dock**.
   Leave the display cable in place. Wait for the picture, then reconnect the
   dock. If there is still no picture, reseat only the display cable with the
   dock disconnected.

Check `hyprctl monitors` for `2560x1440` at about `143.912 Hz`, and confirm the
keyboard, mouse, and charging still work. The kernel clue is `waits for a free
external display pipeline` (`journalctl -b -k --no-pager -g 'free external display pipeline'`).
This is a manual plug-order workaround, not something bootstrap applies.
See `PLAN.md` §1.1 for the diagnosis and the separate USB 2 speed limitation.

### ViewSonic color output

Bootstrap's `HYPR` step installs `omarchy/hypr/monitors.lua` and requests 10-bit
output on `DP-1` and `DP-2`. Omarchy's monitor panel still controls mode and
scaling. This avoids Hyprland's wide-gamut warning with Asahi's EDID color
management. The rules also apply to other displays connected on those ports.

Verified `XRGB2101010` on `DP-1` at 2560×1440, 143.912 Hz and scale 1.6 with
`hyprctl monitors -j`. The earlier `DP-2` rule was also verified. After
reconnecting or rebooting, check the format, the picture and any warning.

### Desk and battery idle behavior

Bootstrap's `POWER` step installs `omarchy-idle-power.timer` as a user timer.
The screensaver still starts after 2½ minutes of inactivity. The lock starts
at **15 minutes total on AC** and **5 minutes total on battery**. This doesn't
change suspend, lid behavior, power profiles, or charge limits. The timer checks
about every 15 seconds; an idle countdown already in progress keeps its old
limit until the next idle cycle.

After reinstall, plug in and unplug, waiting up to 20 seconds after each change.
Check `omarchy debug idle` for `lock: 900` on AC and `lock: 300` on battery.
To opt out on reinstall, use `SKIP_POWER=1`. On an installed system, disable
it with `systemctl --user disable --now omarchy-idle-power.timer` and reset
`idle.lock` to `300` in `~/.config/omarchy/shell.json` if needed.

### Chawan in the terminal

Bootstrap's `PACKAGES` step installs Chawan. Run `cha https://example.com` to
browse, or `cha --version` to check the installation after reinstalling. Zen
remains the default browser.

### Graphical browser in the terminal

Bootstrap's `MISE` step installs the pinned ARM64 release of terminal-browser.
In Ghostty, run `terminal-browser open https://example.com` and check that the
page renders and accepts input. This is separate from the text browser Chawan.
Update the mise pin and lockfile rather than running `terminal-browser upgrade`.

### Audio equalizer

Bootstrap's `PACKAGES` step installs EasyEffects and its LSP equalizer plugin.
Open EasyEffects after reinstalling and check that the equalizer is available.
Bootstrap does not configure an EQ preset, startup at login, or a DAC profile.

### Spotify in the terminal

On ARM64, bootstrap's `APPS` step installs the pinned upstream ncspot release
from `omarchy/packages/ncspot/PKGBUILD` instead of the pre-OAuth repo version.
Run `ncspot --version` to check it. To sign in, run `ncspot` and follow its
browser authorization prompts on this machine. Spotify Premium is required;
verify login and playback yourself. Bootstrap doesn't handle credentials.

### D6. Later, whenever
- [ ] Optional apps (extra fonts, Zed, VS Code, Emacs, WezTerm, Alacritty, calibre, …):
  `bash ~/omarchy-move-plan/omarchy/bootstrap.sh later` (~1.7 GB), or one at a time with `omarchy pkg add <name>`
- [ ] Steam: `omarchy-install-gaming-steam` (a few GB, then your games)
- [ ] Updates: **Super+Space → Update**, or run `omarchy update`
- [ ] Check what's drifted from your lists: `bash ~/omarchy-move-plan/omarchy/pkg-drift.sh`

---

## Backlog (as of 2026-12-05)

Done on the real machine: install, bootstrap, keyboard + trackpad, monitor
(PLAN.md §1.1), Nushell + Ghostty, mise tools, gh login, screenshot and Zen DRM checks,
and reboot through the QWERTY disk-unlock prompt.

Bootstrap also restores Windows-style workspace switching (`Super+Ctrl+←/→`);
`Super+Tab` and `Super+Shift+Tab` still work. After a fresh install, check the
monitor's saved refresh rate and Superwhisper's input device separately; their
per-device settings aren't restored by bootstrap.

- [ ] Tailscale: `omarchy-install-service-tailscale` (asks for your password, then a browser login).
      Then `sudo tailscale set --operator=$USER`, so the DNS buttons work without a password
- [ ] Restore `~/.ssh` (`chmod 700 ~/.ssh && chmod 600 ~/.ssh/id_*`), GPG keys, `~/.password-store`, `~/.azure`, `~/.databrickscfg`
- [ ] `az login`, `databricks auth login`
- [ ] Re-install your own uv tools (databricks-repl, pykatas, …)
- [ ] Optional: `bootstrap.sh later`, Steam, WezTerm Ctrl+=/- keys

---

## Oberon (PS5, CachyOS)

Oberon starts in Hyprland, set up like Omarchy. KDE Plasma stays installed as the backup.
Only one of them runs at a time.
Why it is built this way: PLAN.md, section 11.

### Set up from scratch

On a booted PS5-CachyOS image, as user `steam`, with no upgrades pending:

```bash
git clone https://github.com/micke754/omarchy-move-plan ~/omarchy-move-plan
bash ~/omarchy-move-plan/cachyos/bootstrap.sh
```

It restores packages, both desktops' settings, session switching, Docker, mise tools and
dotfiles. By hand afterwards:

- [ ] Theme: Super+Ctrl+T (the first one is Catppuccin). In T3 Code, pick "Omarchy" as the theme
- [ ] `gh auth login`, `git config --global user.name` and `user.email`
- [ ] Zen: finish the welcome screen, sign in. Spotify: run `ncspot` and sign in
- [ ] Zellij: press `y` once when its status bar asks for permission
- [ ] T3 Code: Settings, Sharing & access. Sign in, turn on T3 Connect, then turn on
      "Require approval for new devices"

If an app says secure storage or the keyring is unavailable, quit it fully and open it again.
If that doesn't help, check `systemctl --user status gnome-keyring-daemon`.

If the Bluetooth menu says "Resource Not Ready", the adapter is off: run `bluetoothctl power on`.
If earbuds are connected but missing from the audio outputs, run
`systemctl --user restart wireplumber`, then reconnect them.

To see what the Sennheiser DAC is playing at, run
`cat /proc/asound/Audio/pcm1p/sub0/hw_params` during playback. The rate only changes when
nothing else is playing. If it ever goes back to 7.1, pick "2.0 HD" in `wiremix`, Configuration.

Wi-Fi is off by choice, because Oberon has a network cable and its Wi-Fi shares a chip with
Bluetooth. Bootstrap doesn't set this. Off: `nmcli radio wifi off`. Without a cable, use `on`.
If Bluetooth sound or a controller cuts out, check this first. On 1 Jan 2027 both were more stable
in a short game session after going back to the cable.

`sudo` asks for the login password, and Docker needs `sudo docker`. Changing the PS5's colour
mode and opening PS5 Hardware Control show a password window. If `sudo` itself breaks, use
`pkexec rm /etc/sudoers.d/zz-oberon` in a desktop terminal.

### Switch desktop

Switching closes open apps, and Steam gets up to 30 seconds to save.

| To | Do this |
|---|---|
| Hyprland, from KDE | App launcher, "Switch to Hyprland", or `ps5-session hyprland` |
| KDE or Gaming Mode, from Hyprland | Super+Escape |
| Start in KDE from now on | `ps5-session default plasma` |
| Back to starting in Hyprland | `ps5-session default hyprland` |

If Hyprland crashes or you log out, KDE starts. If it hangs at startup, every start would hang the
same way, so run `ps5-session default plasma` over SSH before you restart.

Black screen: run `ps5-session plasma` over SSH. Without SSH, power cycle and boot Linux
again. Logs are in `/tmp/ps5-hyprland-session.log`.

### Install and remove software

In the app launcher, type "install" or "remove". Both work in KDE and Hyprland, and list every
package with the repo it comes from. PLAN.md section 5.1 says where to get what.

- To keep a package on a rebuilt machine, add it to `cachyos/packages.txt`.
- `bash ~/omarchy-move-plan/cachyos/pkg-drift.sh` shows what isn't in a list yet.
- "BLOCKED: this would change how the PS5 boots" means the guard worked. Pick another package.
- If a download fails, run `ps5-update` and try again.

### Updates and memory

- `oberon-updates` lists newer versions of Omarchy, system packages and dev tools. It checks every
  Monday too, or the next time Oberon is on, and shows a notification if there is news. The image
  checks for new PS5 kernels daily. Neither installs anything.
- A program that vanished may have been closed to save memory: `journalctl -u earlyoom | grep sending`.

### Graphics memory and graphics units

Two startup settings on the PS5's boot partition. Bootstrap doesn't set them, because a mistake in
`cmdline.txt` can stop Linux from starting. Back up each file first (`sudo cp FILE FILE.bak`).

| Setting | File | Value |
|---|---|---|
| 512 MB kept for graphics, not 2 GB | `/boot/efi/vram.txt` | `20000000` (2 GB is `80000000`) |
| All 40 graphics units, not 36 | `/boot/efi/cmdline.txt` | add `amdgpu.ps5_cu_unlock=3` to the end of its one line |

- [ ] Set both by hand on a new machine, then shut down and start through the jailbreak again.
      Warm reboot doesn't apply the memory setting.
- Check: `cat /sys/class/drm/card*/device/mem_info_vram_total` shows `536870912`, and
  `cat /sys/module/amdgpu/parameters/ps5_cu_unlock` shows `3`.
- If games or the picture glitch or hang, remove `amdgpu.ps5_cu_unlock=3` first and start again.
- Why, and what was tested: PLAN.md section 11.

### Fan and heat

The fan follows a temperature curve at all times: at startup, on the lock screen and after sleep.
The PS5 Hardware app doesn't need to be open.

- Change it in the app (Super+Ctrl+H, Fan). Oberon uses the curve you last applied there at every
  start. If there is none, or you pick "Quiet", it uses "Cool": full speed at 80 °C.
- "Full Speed" and "Console Firmware" last only until the next start or until you open the app.
- Check it: `cat /sys/class/hwmon/hwmon*/pwm1` (0 to 255) and `journalctl -b -u oberon-fan`.
- The app's overheat alarm works only while the app runs. The curve doesn't depend on it.

### Themes and backgrounds

All 24 Omarchy themes and their still backgrounds are here. Moving and intro backgrounds aren't.

- Super+Ctrl+T picks a theme, Super+Ctrl+W a background. Both are under Appearance in the menu too.
- A theme recolours Hyprland, the bar, dock, menus, lock screen, Ghostty, Helix, btop, and GTK and
  KDE apps, in both desktops. Zen only follows light or dark. Zellij keeps Catppuccin, which is
  set in the Dotfiles repo.
- Your own themes go in `~/.config/omarchy/themes/`.
- KDE's desktop background stays its own.

### Bar and settings panels in Hyprland

The bar, dock, menu, notifications and panels are Omarchy's own shell, laid out like the Mac's.
Click an icon in the bar, or use the keys:

| Panel | Keys | What it sets |
|---|---|---|
| Display | Super+Ctrl+D | Dimming ("Brightness"), text size, scale, refresh rate |
| Audio | Super+Ctrl+A | Volume, output and input |
| Wi-Fi | Super+Ctrl+N | Networks and their speed |
| Bluetooth | Super+Ctrl+B | Devices, with battery and audio codec |
| Toggles | Super+Ctrl+O | Night light, stay awake, silence notifications |

- A new refresh rate goes back by itself after 15 seconds unless you press "Keep".
- Brightness darkens the picture, not the backlight. Use the monitor's buttons for real brightness.
- KDE apps pick up a new text size the next time they open. Everything else changes at once.
- The screen locks after 15 idle minutes and never turns off.
- KDE has its own display settings, and these don't change them.
- Your choices are in `~/.config/oberon/display` and `~/.config/omarchy/shell.json`. Bootstrap
  only creates the second one if it is missing, and doesn't restore the first.

The shell doesn't update with the system. Run `cachyos/bootstrap.sh` again to get the newest
stable version. `pkg-drift.sh` says when there is one. To check it for problems first:

```bash
sudo pacman -Swdd omarchy/omarchy omarchy/omarchy-settings
bash ~/omarchy-move-plan/tests/cachyos-omarchy.sh
```

No bar after an update: press Super+Enter and run `omarchy-restart-shell`. If that fails, see why
with `journalctl --user -t omarchy-shell`, then re-run the bootstrap. If no shortcut works at all,
Ctrl+Alt+T still opens a terminal. `ps5-session plasma` in it goes back to KDE.

### Dictation: Superwhisper

Installed from Omarchy's repo and set up by bootstrap like on the Mac. It also starts in KDE.

- Alt+Space starts and stops. Or hold Right Alt on its own, talk, and let go: a short press still
  types macrons. In KDE use Ctrl+Alt+Space.
- It runs on Oberon ("Offline Lite", 0.7 GB), so no sound leaves the machine. For more accuracy
  pick Offline (2 GB more) or Cloud in its settings.
- The microphone opens only while you dictate. Pick which one in the settings.
- [ ] By hand: click its bar icon, sign in or activate your licence, pick the microphone, and copy
      your vocabulary from the Mac (`superwhisper vocab export`, then `import`)

### Local AI model

Qwen 3.5 9B runs on the PS5's graphics chip at `http://127.0.0.1:8090`, for this machine only.
The first question loads it, and 10 idle minutes free its 6 GB again.

- Chat: open http://127.0.0.1:8090 in Zen.
- Code: `pi --model oberon/qwen3.5-9b`, or pick "Oberon (local)" in `opencode`. Pi suits it better,
  because its instructions take less of the model's small memory.
- T3 Code: pick Pi as the provider, then "Qwen 3.5 9B (on Oberon)". On a new machine, first turn
  Pi on under Settings, Providers.
- Before a game: `systemctl --user stop oberon-model`. Afterwards: the same with `start`.
- Another model: add it to `cachyos/model/models.ini`. Why this one: PLAN.md section 11.

### Games

Steam has your Steam games, Heroic the ones from Epic, GOG and Amazon. Bootstrap installs both.

- [ ] By hand: sign in to Steam, and to Epic or GOG in Heroic
- Use "proton-cachyos" as the compatibility tool or Wine version. It can add newer upscalers.
- To show FPS and use GameMode, set a Steam game's launch options to `gamemoderun mangohud %command%`.
  Heroic has a switch for each in the game's settings.
- Frame limit for one game: put `fps_limit=48` in `~/.config/MangoHud/wine-<game's .exe name>.conf`,
  for example `wine-HogwartsLegacy.conf`. 48 and 72 divide evenly into the monitor's 144 Hz. Set the
  game's own limit higher, or it wins. Bootstrap doesn't create these files.
- Check GameMode: during a game, `cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor` says
  `performance`. If not, check that `getent group gamemode` lists your user (bootstrap adds it).
- `PROTON_FSR4_UPGRADE=1` before `gamemoderun` swaps a game's FSR 3.1 for FSR 4. Expect it to be
  slow on this chip. Don't change upscalers in online games: anti-cheat can ban for it.
- Stop the local model before a big game (see above), because it can take 6 GB.
- Overflow memory: `swapon --show` lists `/dev/zram0` (7 GB, priority 100) and `/swapfile` (8 GB,
  priority 10). Bootstrap sets up both the file and its priority. To remove it:
  `sudo systemctl disable --now swapfile.swap`, then `sudo rm /swapfile`.
- If games hitch while loading, check `cat /sys/block/sda/queue/read_ahead_kb`. It should say `128`,
  not `65532`. Bootstrap sets it for USB disks (PLAN.md section 11).
  - [ ] By hand: check that it still says `128` after a restart

### Hyprland shortcuts

The keys are Omarchy's own. Super+Space opens the menu, Super+Alt+Space the apps, and Super+K
lists every key. Differences from Omarchy:

- Super+Ctrl+H opens PS5 Hardware Control.
- ChatGPT, YouTube, X, Google Photos, WhatsApp and Google Messages open as Zen windows.
- Super+Escape has Warm reboot, which restarts Linux. Restart and Shut down leave Linux, and
  the PS5 then needs the jailbreak again.
- Install and Remove in the menu pick from all packages. Omarchy's update, security, sharing,
  screen recording and laptop entries are left out.
- The DNS buttons in the Wi-Fi panel include Pi-hole, and change only the connection in use. If
  the Raspberry Pi is off, choose DHCP to get back online.
- Personal tweaks go in `~/.config/hypr/local.lua`, which bootstrap never touches.

### Security: key-only SSH and the firewall

Not on yet, and bootstrap doesn't turn it on. Do this at Oberon, with a second computer that
logs in to it:

1. On the other computer: `ssh-copy-id steam@oberon.local`. If it has no key, run `ssh-keygen` first.
2. On Oberon: `bash ~/omarchy-move-plan/cachyos/security/lockdown.sh try`. Both go off again after
   10 minutes, so a mistake can't lock you out.
3. Check T3 Code from the other computer and your phone, KDE Connect and Steam Remote Play.
4. On the other computer, log in again with `ssh`, then run `lockdown.sh keep` there (same path).

Without step 4, a restart within those 10 minutes leaves SSH on keys only, with no firewall.
`lockdown.sh undo` turns both off, at any time.

The home network can still reach SSH, T3 Code, KDE Connect, Steam Remote Play and Steam's local
transfers. For another port, such as a dev server you open on your phone, add it to
`cachyos/security/firewall.nft` and run `try` and `keep` again. T3 Connect needs no port.
Docker's published ports skip the firewall: use `-p 127.0.0.1:8080:80` to keep one private.

- [ ] SSH key added and `lockdown.sh keep` done

### Not tested yet

- [ ] Suspend and resume while in Hyprland: Super+Escape, Suspend. The console's power button
      wakes it (there is no wake timer). Rest mode is experimental, so save your work first.
      T3 Code blocks suspend while an agent is working
- [ ] `ps5-session warm-reboot`
- [ ] The default desktop after a real power-on (only simulated by restarting the tty1 login)
- [ ] A demanding game for 30 to 60 minutes with all 40 graphics units on
- [ ] A game started from Hyprland (`vkcube` works, both native and through XWayland)
- [ ] The new bar and panels by hand: change the refresh rate once, open a KDE app after a
      theme change, and log in to Hyprland once from KDE
- [ ] Tailscale: `tailscale up --accept-dns=false`, open the link, then turn on "Disable Key Expiry"
      for Oberon on the Machines page
- [ ] Bluetooth stays on after logging in to KDE (bootstrap sets this)
- [ ] Earbuds still work as an output after switching to KDE and back (bootstrap sets this)

## pi400 (Raspberry Pi 400)

A home server with no screen. It runs Tailscale and Pi-hole.
Why it is built this way: PLAN.md, section 12.

### Set up from scratch

1. In Raspberry Pi Imager, write **Raspberry Pi OS Lite (64-bit)** to a microSD card of 32 GB or
   more. Set the hostname to `pi400`, add your user and turn on SSH with your public key.
2. Connect the Pi to the network by cable and give it power. The first start takes a few minutes.
3. From a computer with this repo, copy the scripts over and run them:

```bash
rsync -a --relative pi400 shared pi400.local:omarchy-move-plan/
ssh -t pi400.local bash omarchy-move-plan/pi400/bootstrap.sh
```

It installs both services. By hand afterwards:

- [ ] Tailscale: open the login link the script prints, then turn on "Disable Key Expiry" for
      `pi400` on the admin console's Machines page
- [ ] Deco app: reserve the Pi's address, because devices find Pi-hole by it
- [ ] `sudo pihole setpassword`, then sign in at `http://pi400.local/admin`
- [ ] Point one or two devices' DNS at the Pi's address and use them for a few days. On a computer with
      NetworkManager, change only the home Wi-Fi, so other networks keep their own DNS:

```bash
nmcli connection modify "<Wi-Fi name>" ipv4.dns <Pi address> ipv4.ignore-auto-dns yes ipv6.ignore-auto-dns yes
nmcli connection up "<Wi-Fi name>"
# Undo: the same modify command with ipv4.dns "" and "no" for both ignore settings, then up again
```

On the MacBook and Oberon, the Pi-hole button in the network panel does this. DHCP turns it off
again. With Tailscale connected, the MacBook's button switches Tailscale's DNS instead, so it also works
away from home. On the MacBook, run `bash omarchy/bar/network-panel.sh` after an Omarchy update that changes
the panel.

- [ ] Then set the Pi as the only DNS server in the Deco app. A second server would let devices
      skip the blocking
- [ ] Tailscale admin console, DNS: add the Pi's Tailscale address as a nameserver and turn on
      "Override DNS servers", for blocking away from home

### Look after it

- `ssh pi400` logs in, from this entry in `~/.ssh/config`. On a laptop, use the Pi's Tailscale address
  as the HostName, so it also works away from home:

```
Host pi400
  HostName pi400.local
  User kmichaels
  IdentityFile ~/.ssh/id_ed25519_pi400
  IdentitiesOnly yes
```

- Updates: `sudo apt update && sudo apt full-upgrade`, and `sudo pihole -up` for Pi-hole.
- No DNS anywhere in the house: check the Pi has power. To get back online without it, set the
  Deco's DNS back to automatic.
- A site is broken: `sudo pihole disable 5m` pauses blocking for five minutes.
- Shut down with `sudo poweroff` before you unplug it.

### Network box beside it

The TP-Link Archer C80 only adds network ports. Set up again after a reset:

- [ ] Before you connect it to anything, join its Wi-Fi and choose Access Point Mode. In its normal
      mode it would run a second network.
- [ ] Connect its WAN port to the main Deco. Everything else goes in its LAN ports.
- [ ] Turn off its 2.4 GHz and 5 GHz Wi-Fi.

---

## If something goes wrong

| Problem | Do this |
|---|---|
| "failed retrieving file … 404", or "Package lists are Nh old" | Run `omarchy update` (reboot if asked), then re-run the bootstrap. It's safe to re-run. |
| `omarchy update`: "conflicting files … exists in filesystem" | Check the file with `pacman -Qo <path>`. If no package owns it (a leftover), `sudo mv <path> /tmp/` and run `omarchy update` again. If a package owns it, ask in the Omarchy Discord. **Don't run the bootstrap until the update succeeds.** |
| Bootstrap says "N package(s) are waiting to be upgraded" | The last `omarchy update` didn't finish. Fix that first, then re-run the bootstrap. |
| Keys behave wrong | **Backspace+Escape+Enter** stops keyd. To turn it off: `sudo systemctl disable --now keyd` |
| Trackpad dead, external mice fine | keyd has grabbed the trackpad. `journalctl -b -u keyd \| grep 'Apple SPI'` should show only the **Keyboard** as `match`. Put the keyboard's full id (`05ac:0281:<hash>` from that log) in `[ids]` of `/etc/keyd/default.conf`, then `sudo keyd reload` |
| Direct USB-C → HDMI monitor stays black with the Dell D6000 connected | Unplug only the dock, wait for the picture, then reconnect the dock. See **Desk docking and black-screen recovery** above. |
| Monitor dark on the Dell D6000's DisplayPort ports | Those ports need DisplayLink. Plug the monitor straight into the Mac with USB-C → HDMI for 1440p at 144 Hz (the dock's HDMI port tops out at 1440p at 60 Hz). See PLAN.md §1.1 |
| Hyprland shows config errors | Run `hyprctl configerrors`. Restore the `~/.config/hypr/*.bak.*` copy or delete the bad line, then `hyprctl reload` |
| An update broke something | **Super+Space → System → Snapshots**, pick the one from before the update (it reboots into it); keep it with *Restore This Snapshot* |
| Need macOS | Shut down → **hold power** → choose macOS |
| Installer fails while resizing | **Don't retry.** Post `diskutil list internal` + `diskutil apfs list` in omarchy-mac-installer issue #199 |
| Remove Omarchy completely | Open the Omarchy Installer app in macOS → **Installation → Remove Omarchy…** |
| Stuck | Omarchy Discord: https://discord.gg/tXFUdasqhY |
