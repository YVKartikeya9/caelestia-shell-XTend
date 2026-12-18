<h1 align=center>caelestia-XTend</h1>

<p align=center>Extra features for the <a href="https://github.com/caelestia-dots/shell">caelestia</a> shell, added to your existing setup with one installer.</p>

XTend is a fork of [caelestia-dots/shell](https://github.com/caelestia-dots/shell). You don't
replace your shell with it: `install.py` adds the features you pick to the caelestia you already
have, and can take them out again. The original caelestia README is in
[`README.caelestia.md`](README.caelestia.md).

## Features

| Feature | What it does | How to use it |
|---|---|---|
| **Keybind cheatsheet** | Searchable list of your Hyprland keybinds, grouped by category | `Super + /` |
| **Launcher file search** | Find files and folders in your home folder (fuzzy: `mypres` finds `my_presentation.pptx`), open them or their folder | Type `<` in the launcher |
| **Google search + Exa preview** | Search Google from the launcher; optional AI answer preview | Type `?` in the launcher |
| **Night light** | Warm screen at night (hyprsunset), with a popup to set the temperature; remembers your setting | `Super + Alt + N` |
| **Game mode extras** | caelestia's game mode also switches to the performance power profile, pauses night light and idle locking, and tells gamemoded | `Super + G` |
| **Fan control** *(HP OMEN/Victus)* | Fan mode (auto, max or custom CPU/GPU speeds) while game mode is on; fan speeds on the dashboard | Utilities panel, in game mode |
| **Session countdown** | 10 seconds to cancel before logout, shutdown, hibernate or restart, with a "now" button | Session menu, lock screen buttons |
| **Video wallpaper on an empty desktop** *(caelestia 2.6+)* | A video wallpaper plays only when no window covers the desktop, and pauses otherwise, saving GPU and battery | Automatic, with any video wallpaper |
| **Wi-Fi hotspot + QR code** *(experimental)* | Hotspot toggle, connected devices and a QR code to join, in the network popout | Bar → network icon |

<p align=center>
  <img src="docs/screenshots/cheatsheet.jpg" width="32%" alt="Keybind cheatsheet">
  <img src="docs/screenshots/file-search.jpg" width="32%" alt="Launcher file search">
  <img src="docs/screenshots/hotspot-popout.jpg" width="32%" alt="Hotspot in the network popout">
</p>

## Requirements

- **caelestia-shell 2.6.0 or 2.5.0** (the AUR package), or **caelestia-shell-git** (upstream's latest
  code). Other versions may work: the installer checks every change first and
  skips any feature that doesn't fit.
- **Hyprland** with either caelestia's dotfiles or your own config (Lua or `hyprland.conf`).
- **Python 3** (already there if you have `caelestia-cli`).
- An AUR helper (`paru` or `yay`) for the hotspot's `create_ap`.

## Install

```sh
git clone https://github.com/YVKartikeya9/caelestia-shell-XTend
cd caelestia-shell-XTend
./install.py
```

It shows what it will do and asks before changing anything. Useful options:

```sh
./install.py --check                               # show the plan, change nothing
./install.py --features cheatsheet,filesearch      # skip the menu
./install.py --remove filesearch                   # remove one feature
./install.py --uninstall                           # remove everything XTend added
./install.py --update                              # re-apply after caelestia-shell updates
./install.py --restart                             # restart the shell (if a restart was skipped)
```

Feature names: `cheatsheet`, `filesearch`, `google`, `nightlight`, `gamemode`, `fans`,
`countdown`, `wallpaper-idle`, `hotspot`. Add `--noconfirm` to accept every default.

## What the installer changes

Nothing happens before you confirm, and everything is undone by `--uninstall`.

- **Shell files.** If your shell runs from the package (`/etc/xdg/quickshell/caelestia`), XTend
  copies it to `~/.config/quickshell/caelestia` and edits the copy. Every edit sits next to an
  unchanged upstream line and is marked with an `xtend:<feature>` comment. After a
  `caelestia-shell` update, run `./install.py --update` so the copy picks up the new version.
- **Backups.** The shell is backed up to `~/.local/state/caelestia/xtend-backups/` before
  every change. If the shell fails to load afterwards, the installer rolls back automatically.
- **Packages.** `plocate` and `fd` (file search), `qrencode`, `dnsmasq`, `iptables` and `create_ap`
  (hotspot), via
  `pacman` and your AUR helper. The daily file index (`plocate-updatedb.timer`) is turned on.
  Building `create_ap` asks to import its author's PGP key; that's expected, answer yes.
- **Hotspot root access.** With your OK, `/usr/local/bin/caelestia-hotspot` and
  `/etc/sudoers.d/caelestia-hotspot` (see [Wi-Fi hotspot](#wi-fi-hotspot-experimental-off-by-default)).
- **Fan control access.** On HP OMEN/Victus laptops, with your OK, `/etc/udev/rules.d/90-caelestia-fans.rules`
  (see [Fan control](#fan-control-hp-omenvictus)).
- **Settings.** Hotspot name/password and the Exa key go in `~/.config/caelestia/.env`, readable
  only by you. Uninstalling keeps this file.
- **Keybinds.** XTend's keys (`Super + /`, `Super + Alt + N`, `Super + G`) go in a marked block in `~/.config/caelestia/hypr-user.lua`
  (caelestia's dotfiles), or in `~/.config/hypr/xtend.lua` loaded from your own config. A key
  that's already taken is left alone. With your OK, the installer also adds descriptions to your
  existing keybinds so the cheatsheet can show them (`scripts/describe-keybinds.py`, with a
  `.xtend-bak` backup).
- **Shell restart.** Every running caelestia shell is restarted, and its log checked for errors.
  While the installer runs it keeps your screen from locking (caelestia's idle inhibitor), and
  it never restarts the shell while the screen is locked: it waits for you to unlock first.

What was installed is recorded in `~/.config/caelestia/xtend.json`.

## Feature notes

### Wi-Fi hotspot (experimental, off by default)

The hotspot needs root to run `create_ap`. With your OK, the installer sets that up narrowly:

- a small root-owned helper, `/usr/local/bin/caelestia-hotspot`
  ([`system/caelestia-hotspot`](system/caelestia-hotspot)), which can only **start** or **stop**
  the hotspot. The name and password go in on stdin and into a root-only file under `/run`, so they
  never show up in `ps`.
- a sudo rule, `/etc/sudoers.d/caelestia-hotspot`, that lets your user run exactly those two
  commands without a password. The rule is checked with `visudo` before and after it's installed.

That's all the hotspot can do as root. Don't give your user password-free `sudo` for `create_ap`,
`ip`, `iw` or `killall` instead: `sudo ip netns exec` alone runs any command as root. If you have
such a rule from an older setup, the installer points it out so you can remove it.
`./install.py --remove hotspot` removes the helper and the rule again.

Set the name and password in `~/.config/caelestia/.env`:

```sh
HOTSPOT_SSID="my-hotspot"
HOTSPOT_PASS="8 to 63 characters"
```

### Google search and the Exa preview

`?` always works as a Google search. The AI answer preview only runs if you add an
[Exa](https://exa.ai) API key to `~/.config/caelestia/.env` as `EXA_API_KEY="..."`. When it's
set, what you type after `?` is sent to `api.exa.ai`.

### Game mode extras

These add to caelestia's own game mode (no animations, blur, gaps or shadows) rather than
replacing it. While game mode is on:

- the power profile is **performance**, and the one you had comes back afterwards
- night light is paused, if it's installed (you can still turn it back on)
- the screen doesn't lock, turn off or sleep when idle
- [gamemoded](https://github.com/FeralInteractive/gamemode) is told, if the `gamemode` package is
  installed, so its own optimisations apply too

What was changed is saved in `~/.local/state/caelestia/gamemode.json`, so restarting the shell
during game mode keeps everything as it is.

### Fan control (HP OMEN/Victus)

For HP laptops whose fans the kernel's `hp-wmi` driver exposes (a hwmon device named `hp`).
Outside game mode the fans always follow HP's automatic curve. While game mode is on, the
utilities panel has a fan card: **Auto**, **Max**, or **Custom** CPU and GPU fan speeds (30-100%).
Your choice is saved in `~/.local/state/caelestia/fans.json` and used every time game mode is on.

The fan files are root-only, so with your OK the installer adds a udev rule,
`/etc/udev/rules.d/90-caelestia-fans.rules`, that makes just the fan mode and the two fan speeds
writable for your user's group. `./install.py --remove fans` removes it.

### Session countdown

Logout, shutdown, hibernate and restart from the session menu wait 10 seconds first, with
**Cancel** (or Esc) and a button to do it right away. On caelestia 2.6 and later the lock
screen's power buttons do too; unlocking cancels a countdown started there.

caelestia hides the lock screen's power buttons by default. To show them, set
`lock.enableSessionControls` to `true` in `~/.config/caelestia/shell.json`:

```json
"lock": { "enableSessionControls": true }
```

### Video wallpaper on an empty desktop

caelestia 2.6 already pauses a video wallpaper on the lock screen and behind fullscreen windows.
With this feature it plays only while the desktop on that monitor is empty, so it isn't decoding
video behind windows you can't see past.

- Any tiled window pauses it.
- A floating window pauses it only if it covers more than half the screen and its centre is near
  the screen's centre (within 15% of the width and height). Small or off-to-the-side floating
  windows, like a calculator or picture-in-picture, leave it playing.
- An open special workspace (scratchpad) with windows counts as covering the desktop.
- Each monitor decides on its own.
- Pausing waits 300 ms, so flicking through workspaces doesn't stutter the video; resuming is
  instant. A paused video keeps its frame and continues from the same spot.
- The wallpaper play/pause toggle in the utilities panel still turns the video off entirely.

Needs caelestia 2.6 or later; on 2.5 (no video wallpapers) the installer skips it.

### File search

Results come from `plocate`'s index (updated daily) plus a live `fd` search, limited to your home
folder. Matching is fuzzy but in order: the letters you type must appear in the name in the same
order, with anything in between, so `report2026` finds `report_2026_final.pdf` but `hi_hello`
doesn't find `hello_hi.txt`. Exact and substring matches rank first. Caches, dependency folders
(`.cache`, `node_modules`, `__pycache__`, `.venv`, `venv`, `site-packages`, `.git`) and app data
(Trash, Steam, `~/.vscode`, Brave's profile) are left out.

Clicking a result opens it with its default app. A `.desktop` file launches its app instead, and a
program or library (which can't be "opened") shows its folder. The folder button next to each
result always opens the containing folder.

## Fresh caelestia installs: known problems

These are upstream issues, not XTend's, but you'll likely hit them on a new system:

- **`caelestia install` fails with "pipewire-jack and jack2 are in conflict".** Installing
  `caelestia-cli` first can pull in `jack2`. Run `sudo pacman -S pipewire-jack` (accept
  replacing `jack2`) before `caelestia install`.
- **The Quickshell build hangs while cloning.** Its git server (`git.outfoxxed.me`) is sometimes
  unreachable. Point the `quickshell-git` PKGBUILD's source at the official GitHub mirror,
  `https://github.com/quickshell-mirror/quickshell.git`, and build again.
- **Logging out leaves a black screen (SDDM with a uwsm session).** caelestia's logout ends the
  whole login session. That also kills SDDM's helper process, and SDDM 0.21 reads the helper's
  exit as a failed login, so it never shows the login screen again. Make logout stop the
  compositor instead, in `~/.config/caelestia/shell.json`:

  ```json
  "session": { "commands": { "logout": ["uwsm", "stop"] } }
  ```

  If your `launcher.actions` list has a Logout entry, give it the same `"command"`. If you're
  already stuck on the black screen, switch to a text console (`Ctrl + Alt + F3`), log in and run
  `sudo systemctl restart sddm`.

## Development

The edits each feature makes are defined in [`xtend/features.py`](xtend/features.py) and applied
by [`xtend/engine.py`](xtend/engine.py). This branch's edited files are generated from that, so
the branch is always "caelestia v2.5.0 + every feature".

```sh
python3 tests/test_edits.py
```

checks every combination and install order of features against clean v2.5.0: everything
installs, the QML stays valid (needs Qt 6's `qmlformat`), removing restores upstream byte for
byte, and the branch matches the installer's output.

## License

GPL-3.0, like caelestia (see [LICENSE](LICENSE)). This is a modified version of
[caelestia-dots/shell](https://github.com/caelestia-dots/shell) v2.5.0, changed from
October 2026 onwards. Upstream files that XTend edits are listed in `xtend/features.py`, and
every edit in them is marked `xtend:<feature>`. All credit for caelestia itself goes to its
authors.
