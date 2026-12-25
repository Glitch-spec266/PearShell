<h1 align="center">PearShell</h1>

<p align="center"><img width="128" height="128" alt="PearShell logo" src="PearShell/assets/pearshell-logo.png" /></p>

<p align="center">
  A Mac-style desktop shell for <b>Hyprland</b>, built on <a href="https://quickshell.org">Quickshell</a>: menu bar, Dock,
  notch, Spotlight,<br>Control Center, Mission Control, widgets and a lock screen, in one process.
</p>

PearShell is a fork of **[MacShell](https://github.com/0-ss/MacShell)** by Rickky (0-ss) that adds a notch and fixes crashes.
It is a parody name: PearShell is not made by, or connected to, Apple.

## What is different from MacShell

**The notch** (Settings → Notifications → Dynamic Island). It grows out of the top edge when there is something to show, and is
gone when there is not:

<p align="center"><img width="100%" alt="The notch: its menu, music, and a notification" src="docs/notch.png" /></p>

- Music with controls, notifications, timers and alarms, and short alerts for charging, low battery, microphone, camera and
  screen sharing.
- A small dot left of the desktop numbers opens its menu: apps ranked by how often you use them (type to search, Return to open),
  the player, quick timers, Stay Awake, and the next calendar event. Also `qs -c PearShell ipc call island toggle`.
- It does not poll, and nothing is drawn while it is hidden. Glass on mains power, solid black on battery.

**Fixes**

- The `invalid object` crash when windows close ([MacShell #41](https://github.com/0-ss/MacShell/issues/41)): the shell no longer
  captures every window while no glass is on screen. See [Known issues](#known-issues) for what is left of it.
- Stopping an alarm or a finished timer could end the whole shell.
- Notifications that never went away ([#79](https://github.com/0-ss/MacShell/issues/79)).
- Apps started from the shell could inherit a limit that kills them ([#61](https://github.com/0-ss/MacShell/issues/61)).
- The lock screen refused the right password on systems without hyprlock ([#62](https://github.com/0-ss/MacShell/issues/62)).
- Another user of the same computer could prepare your folder of the optional login screen and so overwrite your files.
- Subtraction in the Spotlight calculator.

**Also new:** choose the menu bar logo (pear, Apple, your own picture, or none) and whether your system's logo sits next to it
(Settings → Menu Bar).

> **Heads up:** this targets **Hyprland 0.55+ with a Lua config** (`hyprland.lua`) and a recent **Quickshell (0.3.x)**.
> See [Requirements](#requirements) and [Known issues](#known-issues).

**Coming from MacShell?** Uninstall it first (`install.sh --uninstall` in its folder), or both start. PearShell uses the same
settings files for the bar and the Dock, and copies the rest over at the first install.

## Screenshots

### PearShell

**The whole desktop:** widgets, the menu bar on top and the Dock at the bottom.

<p align="center">
  <img width="100%" alt="PearShell desktop: widgets, the menu bar on top and the Dock at the bottom" src="https://github.com/user-attachments/assets/600f75bc-b4d1-442d-bec5-41ee7dfa5023" />
</p>

<p align="center">
  <img width="486" height="674" alt="image" src="https://github.com/user-attachments/assets/95f97669-3d3e-4859-965d-affcb1499f6a" />

</p>

**The Dock,** with Liquid Glass.

<p align="center">
  <img width="100%" alt="The PearShell Dock with Liquid Glass" src="https://github.com/user-attachments/assets/edf45f8f-b71a-4bc5-9880-46dafbebf47c" />
</p>

**Control Center (New)**

<p align="center">
  <img width="313" height="510" alt="image" src="https://github.com/user-attachments/assets/cb6c5708-5786-4328-89bd-24737d39e482" />
</p>

### PearLock

<table align="center">
  <tr>
    <td align="center" width="50%">
      <img width="100%" alt="PearLock lock screen" src="https://github.com/user-attachments/assets/6ef28e50-612f-4e7b-9822-c0aa0168a6ae" />
      <br>
      <sub>Lock screen</sub>
    </td>
    <td align="center" width="50%">
      <img width="100%" alt="PearLock lock screen with the media player" src="https://github.com/user-attachments/assets/0d15dc6f-8def-47dc-8e42-fa2959e7e5eb" />
      <br>
      <sub>Lock screen media player</sub>
          <td align="center" width="50%">
    </td>
  </tr>
</table>

## Files

```
PearShell/               (this repository)
├── install.sh          installer
├── README.md
├── PearShell/           the shell      ->  ~/.config/quickshell/PearShell
└── PearLock/            the lock screen ->  ~/.config/quickshell/PearLock
```

The two are installed as **separate** Quickshell configs (neither lives inside the other).

**PearShell**

| File | Purpose |
|---|---|
| `shell.qml` | Entry point. Shared hub: window geometry, wallpaper lookup, capture gating. |
| `MacBar.qml` | Menu bar, Control Center, Spotlight, notifications, switcher, screenshots, wallpaper picker. |
| `MacDock.qml` | Dock, window previews, and the Settings window. |
| `ClockApp.qml` | The Clock app window (opened from the menu bar clock). |
| `MacWidgets.qml` | Desktop widgets layer (data, placement, editing). |
| `WidgetVisual.qml` | Draws one widget; shared by the desktop layer and the Liquid Glass backdrop, so menus refract the widgets too. |
| `WeatherWidget.qml`, `WeatherIcon.qml`, `WeatherHourCol.qml`, `CalendarWidget.qml`, `ClockWidget.qml`, `PlayerWidget.qml`, `PlayerArt.qml`, `PlayerBtn.qml`, `PlayerGlyph.qml`, `ImageWidget.qml`, `MarqueeText.qml` | The widgets and their helpers (`ImageWidget.qml` shows a picture of your choice). |
| `SPopUp.qml`, `Dissolve.qml`, `MorphText.qml`, `MorphGlyph.qml`, `WGlyph.qml`, `ClockGlyph.qml`, `Wheel.qml` | Shared UI pieces and effects. |
| `liquidglass.frag` (+ `contourglow`, `tintcard`, `dust`, `burn`, `fade`) | Shaders. Prebuilt `.frag.qsb` files ship next to them; `liquidglass.frag` is recompiled with `qsb` on first run. |
| `EmojiData.js` | Emoji fallback data for Spotlight (from [gemoji](https://github.com/github/gemoji), MIT). |
| `pearshell-update` | Puts the previous install back (`rollback`) or shows what is installed (`status`); it never goes online. The installer also writes `pearshell-start`, the script the Hyprland autostart runs. |
| `apple-logo-black.svg`, `apple-logo-white.svg` | Menu bar logo. |
| `assets/` | Icons and the credits pictures. |

**PearLock**

| File | Purpose |
|---|---|
| `shell.qml` | Entry point: session lock, IPC (`lockscreen`), preview mode. |
| `LockScreen.qml` | The lock screen UI and PAM password check. |
| `lock-via-ipc.sh` | Helper for your keybind: starts PearLock if needed, then locks. |
| `Glass.qml`, `Glyph.qml`, `MorphGlyph.qml`, `MorphText.qml`, `ClockGlyph.qml`, `ContourGlow.qml` and the `*.frag` / `*.qsb` shaders | Visuals. |
| `hyprland.lua` | Snippet with the keybind (copy it into your config). |

and more files...

## Requirements

### Required

| What | Why |
|---|---|
| **Hyprland ≥ 0.55, running a Lua config** (`~/.config/hypr/hyprland.lua`) | Window actions, the Alt+Tab focus, "paste after picking", Log Out and the floating Settings window use Lua dispatches (`hyprctl dispatch 'hl.dsp…'`, `hyprctl eval`). On older versions or a `.conf` session these actions fail; the bar, Dock, glass and previews still work. Quick test: `hyprctl dispatch 'hl.dsp.no_op()'` must not error. |
| **Quickshell ≥ 0.3.0** (0.3.2 recommended) | Needs the Hyprland module (`HyprlandToplevel`, `lastIpcObject`, Lua-config support), `ScreencopyView`, `IpcHandler`, and the UPower / Pipewire / Mpris / SystemTray / Notifications services. |
| Quickshell built with **Wayland**, **Hyprland**, **Screencopy → Hyprland Toplevel Export**, **Pipewire**, **UPower**, **Mpris**, **System Tray** | Distro packages normally enable all of these. Check the build info that `qs` prints in its logs. |
| **Qt 6.5+** with `qt6-declarative`, `qt6-wayland`, **`qt6-shadertools`** (provides `qsb`) | `QtQuick.Effects` (MultiEffect) needs 6.5+. `qsb` compiles `liquidglass.frag` on first run. Without it (and without a prebuilt `liquidglass.frag.qsb`) the glass falls back to "Normal Blur". |
| `qt6-svg` (recommended) | SVG app icons. |
| `hyprctl`, `sh`, `xdg-open` | Core. |
| An **icon theme** (Papirus, Adwaita, …) set for Qt apps | App icons in the Dock and Spotlight come from the system theme. If icons are blank, set one with `qt6ct` or `QS_ICON_THEME`. |
| `curl`, `tar` | Used by the dependency step and by the Weather widget. |
| Font **Inter** (default) | Falls back to the system font; "Noto Sans" / "System" can be chosen in Settings. |

### PearLock (only if you use the lock screen)

| What | Why |
|---|---|
| A PAM stack at `/etc/pam.d/hyprlock` (installed by the `hyprlock` package) | PearLock checks passwords with it. The installer warns if the file is missing. |
| Quickshell with the **Pam** and **session-lock** modules | Distro packages normally include them. |
| Hyprland `misc:allow_session_lock_restore` (recommended) | Lets a restarted PearLock take over a lock if it ever dies. |

### Optional (missing tools just disable that feature)

| Feature | Tool(s) |
|---|---|
| Screenshots (Print key) | `grim`, `wl-clipboard` (clipboard copy), `libnotify` (`notify-send`) |
| Clipboard history + Emoji (Spotlight) | `wl-clipboard`, `cliphist` (the shell starts the `wl-paste --watch cliphist store` watchers itself) |
| Screen recording | `wf-recorder` |
| Color picker | `hyprpicker` |
| Night Shift | `hyprsunset` |
| Brightness | `brightnessctl` |
| Wi-Fi / VPN / Ethernet | NetworkManager (`nmcli`); fallback editor `nm-connection-editor` or `nmtui` |
| Bluetooth | `bluez` (`bluetoothctl`) **and the `bluetooth` service running** (`sudo systemctl enable --now bluetooth`; the installer offers to do this), `rfkill` (util-linux) to un-block the adapter |
| Audio device routing | `wpctl` (WirePlumber) or `pactl` |
| Privacy indicators | PipeWire (`pw-dump`) |
| Keep Awake | `systemd-inhibit` |
| Lock / Sleep / Restart / Shut Down | `loginctl`, `systemctl` (UWSM sessions are stopped via `uwsm`) |
| Trash watching / emptying | `inotify-tools` (`inotifywait`), `ktrash6`/`ktrash5`, or a file manager (`dolphin`, `nautilus`, `thunar`, `nemo`, `pcmanfm-qt`) |
| Folder pickers in Settings, picking a picture for an Image widget | `zenity`, `kdialog` or `yad` |
| UI sounds | `python-numpy` (the installer synthesizes them once) |
| Do Not Disturb (Focus) | `dunstctl`, `makoctl` or `swaync-client` (only if you keep one of those) |
| Emoji search keywords | `emoji-test.txt` from the `unicode-emoji` package (otherwise `EmojiData.js` is used) |
| Setting the wallpaper | `awww` (recommended; its daemon is started for you). Fallbacks: `swww`, Noctalia, `hyprpaper`, `swaybg` — or set a command yourself (see [Wallpaper](#wallpaper)) |
| Animated (video) wallpapers | `mpvpaper`, `ffmpeg` (thumbnails and previews) |
| Installer extras | `rsync` (faster file sync) |
| Default apps | terminal `kitty`, file opener `xdg-open` — change `terminal`, `launcher`, `filesCmd`, `clipboardCmd` in `~/.config/macbar/settings.json` |

### Conflicts

This shell **replaces** your bar, dock and notification daemon. Stop anything that overlaps:

- Other bars/shells (waybar, hyprpanel, ags, Noctalia, Caelestia, …) and docks (nwg-dock, …).
- Notification daemons (`dunst`, `mako`, `swaync`): the bar owns `org.freedesktop.Notifications`.
  `systemctl --user disable --now dunst` (or `mako` / `swaync`).

## Install

1. Install the requirements above. On Arch, for example:
   ```sh
    sudo pacman -Syu
    
    sudo pacman -S --needed \
      hyprland quickshell hyprlock awww \
      qt6-base qt6-declarative qt6-wayland qt6-shadertools qt6-svg \
      grim slurp wl-clipboard wf-recorder cliphist \
      libnotify brightnessctl \
      networkmanager bluez bluez-utils \
      inotify-tools \
      inter-font noto-fonts noto-fonts-emoji \
      xdg-desktop-portal-hyprland \
      xdg-utils polkit \
      pipewire wireplumber pipewire-pulse \
      kitty
   ```
   Other distros: install the equivalents. Fedora has a Quickshell COPR; Nix has `pkgs.quickshell`.
   You can skip this: the installer checks every requirement (tools, Qt libraries, fonts, icon theme, portals,
   `hyprlock`, the optional helpers such as `awww`, `zenity`, `slurp`, `ffmpeg`) and installs the missing ones for you
   with pacman, dnf or apt, after asking once (`-y` skips the question). Packages that are not in the main
   repositories, such as `quickshell` or `awww`, come from the AUR (`yay` / `paru`; on Arch the installer can build
   `yay` for you) or the Fedora COPR. It also enables the `bluetooth` service, which Bluetooth needs.
   `bash install.sh --deps-only` does just this step.
   Hyprland 0.55+ with a Lua config may need a newer package than your distro ships, so check `hyprctl version`.
   Debian/Ubuntu have no `quickshell` / `hyprland` packages: build those from source.
2. Clone this repository and run its installer:
   ```sh
   git clone https://github.com/Glitch-spec266/PearShell
   cd PearShell
   bash install.sh
   ```
   and choose 1.

   It installs **PearShell** to `~/.config/quickshell/PearShell` and **PearLock** to `~/.config/quickshell/PearLock`,
   and adds the autostart and keybinds to your Hyprland config: a .lua file called `pearshell.lua` which is located here `/.config/hypr/` (Hyprland 0.55+),
   when there is no Lua config. The block runs `~/.local/bin/pearshell-start`, which waits for
   the compositor, never starts a second copy and restarts the shell if it crashes. Remove the block between the
   `PearShell (added by install.sh)` markers to undo it. Your settings are never touched, and the previous
   install is backed up first (last 3 kept in `~/.local/share/pearshell/backups/`).

   This fork never downloads itself: exactly the files in the clone are installed.

   Don't reach the install folders through a symlink; Quickshell ≥ 0.3 derives its state folders from the link path.
4. Try it:
   ```sh
   qs -c PearShell
   ```
   On first run with the Liquid Glass style, `liquidglass.frag` is compiled with `qsb` and cached in
   `~/.config/macdock/liquidglass.frag.qsb`. Watch for `[macbar-glass] state: ready` in the log.
5. Add the Hyprland config below, then autostart it.

### Installer options

| Option | Effect |
|---|---|
| `-y`, `--yes` | Don't ask questions (answer yes). |
| `--no-deps` | Skip the dependency check and package installation. |
| `--deps-only` | Only check / install dependencies (and enable the services below), then stop. |
| `--doctor` | Check the whole setup (environment, services, wallpaper, shaders, Hyprland, GPU) and explain each problem. |
| `--low-power` | Settings for older computers: no live window capture, no magnification, plain blur, no real-time glass. |
| `--no-services` | Don't enable system services (bluetooth, NetworkManager, power-profiles-daemon, PipeWire). |
| `--no-autostart` | Don't touch the Hyprland config. |
| `--no-rules` | Don't add the Liquid Glass layer rules to the Hyprland config. |
| `--no-lock` | Install PearShell only, without PearLock. |
| `--from-dir DIR` | Install from another local folder. |
| `--uninstall` | Remove PearShell and PearLock (settings are kept). |

Environment: `PEARSHELL_FROM_DIR`, `PEARSHELL_DEST`, `PEARLOCK_DEST`.

## Updating

Automatic updates are off in this fork: nothing checks for, downloads or runs new code. Run `git pull` in your clone, then
`bash install.sh` again; your settings stay. `pearshell-update rollback` puts the previous install back.

## Host desktop settings

For a desktop that already has its own wallpaper, window titlebars or locker. All of them are optional keys in
`~/.config/macbar/settings.json`; without them the shell behaves as before.

| Key | Effect |
|---|---|
| `"externalWallpaper": true` | The desktop draws the wallpaper. The shell starts and calls no wallpaper program. |
| `"wallpaperPath": "/path"` | The picture the glass refracts, read again when the file changes. |
| `"wallpaperCommand": ["program", "arg"]` | Run with the picture's path added when a wallpaper is picked in the shell (with `externalWallpaper`). |
| `"windowControls": false` | No titlebars from the shell. |
| `"lockCommand": ["program", "arg"]` | Run instead of PearLock (PearLock stays the fallback when the program is missing). |

`qs -c PearShell ipc call window minimize` minimises the focused window with the genie, `window restore` brings the last one back.

## Hyprland configuration (Lua)

```lua
-- autostart (remove other bars / docks / notification daemons first).
-- install.sh adds this for you; pearshell-start waits for the compositor and restarts the shell if it crashes.
hl.on("hyprland.start", function()
    hl.exec_cmd("sh ~/.local/bin/pearshell-start")
end)

-- layer rules: blur for the glass surfaces
hl.layer_rule({ name = "macdock",  match = { namespace = "macdock"  }, blur = true, ignore_alpha = 0.2,  no_anim = true })
hl.layer_rule({ name = "macspot",  match = { namespace = "macspot"  }, blur = true, ignore_alpha = 0.05, no_anim = true })
hl.layer_rule({ name = "macbarbg", match = { namespace = "macbarbg" }, blur = true, ignore_alpha = 0.05, no_anim = true })
hl.layer_rule({ name = "macshot",  match = { namespace = "macshot"  }, no_anim = true })   -- optional: no fade on the screenshot picker
hl.layer_rule({ name = "macpolkit", match = { namespace = "pearshell-polkit" }, blur = true, ignore_alpha = 0.6, no_anim = true })

-- The Settings window floats and centres itself when it opens, so it needs no window rule.

-- keybinds (the name after -c is the config folder name, case-sensitive)
local qs = "qs -c PearShell ipc call "

hl.bind("SUPER + V",          hl.dsp.exec_cmd(qs .. "spotlight clipboard"))
hl.bind("SUPER + period",     hl.dsp.exec_cmd(qs .. "spotlight emoji"))
hl.bind("SUPER + Space",      hl.dsp.exec_cmd(qs .. "spotlight toggle"))
hl.bind("ALT + TAB",          hl.dsp.exec_cmd(qs .. "switcher next"))
hl.bind("PRINT",              hl.dsp.exec_cmd(qs .. "screenshot region"))

-- Mission Control: swipe up with three fingers (again, or down, to leave); swipe down = the windows of the app you are in.
-- A global shortcut of the shell (no process is started), fired by `start`: as soon as Hyprland recognises the swipe, not when the
-- fingers are lifted. Needs Hyprland 0.55+ (Lua gestures). Inside Mission Control a three-finger sideways swipe changes desktop: the shell borrows
-- the horizontal 3-finger gesture while it is open and gives Hyprland's `action = "workspace"` back when it closes.
pcall(hl.gesture, { fingers = 3, direction = "up",   action = { start = function() hl.dispatch(hl.dsp.global("pearshell:missionControl")) end } })
pcall(hl.gesture, { fingers = 3, direction = "down", action = { start = function() hl.dispatch(hl.dsp.global("pearshell:appExpose")) end } })
hl.layer_rule({ name = "macmission", match = { namespace = "macmission" }, no_anim = true })   -- the view animates itself

-- PearLock (lock screen)
hl.bind("SUPER + L",          hl.dsp.exec_cmd("sh ~/.config/quickshell/PearLock/lock-via-ipc.sh"))
```

Change `SUPER + L` if that key is already used. On a classic `hyprland.conf` the same bind is
`bind = SUPER, L, exec, sh ~/.config/quickshell/PearLock/lock-via-ipc.sh`.

Also make sure **blur is enabled** in your Hyprland `decoration` settings, or the "Normal Blur" style won't blur.

### IPC reference

`qs -c PearShell ipc call <target> <function>`

| Target | Functions |
|---|---|
| `spotlight` | `toggle`, `clipboard`, `emoji`, `apps` |
| `screenshot` | `region`, `screen`, `window` |
| `missioncontrol` | `toggle`, `open`, `close`, `app` (App Exposé: the windows of the focused app, minimized ones at the bottom). Inside: three-finger sideways swipe or Ctrl+←/→ change desktop (while it is open the shell borrows Hyprland's 3-finger horizontal gesture and gives `action = "workspace"` back on close; `PEARSHELL_MC_SWIPE=0` leaves it alone) |
| `wallpapers` | `toggle`, `open`, `close` |
| `switcher` | `next`, `prev`, `commit`, `cancel` |
| `settings` | `open` (works even if both the bar and the Dock are disabled) |
| `widgets` | `refresh` (re-fetch the weather), `edit true\|false` (move / remove desktop widgets) |
| `glass` | `captures true\|false` (window previews on/off, same as Settings → Dock Behavior → *Live window capture*) |

## PearLock

A macOS-style lock screen using the same Liquid Glass look (see the [screenshots](#pearlock-1) above). Each lock runs in
its own process (a Wayland session lock is used once), and `lock-via-ipc.sh` starts a fresh one for every lock, so the
keybind above is all you need.

```sh
sh ~/.config/quickshell/PearLock/lock-via-ipc.sh        # lock now (what the keybind runs)
qs -c PearLock ipc call lockscreen lock                 # same, if an IPC-ready PearLock is already running
qs -c PearLock                                          # lock immediately, one-shot (e.g. from hypridle)
PEARLOCK_PREVIEW=1 qs -c PearLock                        # preview the design as a window, no real lock
```

Passwords are checked with PAM (`/etc/pam.d/hyprlock`). To lock on idle or before sleep with `hypridle`, set
`lock_cmd = sh ~/.config/quickshell/PearLock/lock-via-ipc.sh`.

## Dock icon tint

Settings → Desktop & Dock → Icon Tint re-colours every Dock icon with one colour (pick a swatch or type a hex
colour) and works with any icon pack: each icon is desaturated and colourised with your colour, with a small
brightness lift so light colours (green, yellow...) stay vivid and black stays dark. **Strength** keeps some of the
original colours. It needs no shader build and no extra packages.

## Desktop widgets

Settings → General → Desktop Widgets. Weather, Calendar, Clock, Player and **Image** widgets, each in Small, Medium
and Large. **Widget size** scales every widget and the grid together (60 % to 150 %); widgets snap back onto the
grid when you let go of the slider.

An Image widget shows a picture you choose: press **+ S / M / L** on the Image row and pick a file (needs `zenity`,
`kdialog` or `yad`). The picture is copied to `~/.config/macwidgets/images`, so it keeps working if the original
moves. To change it later use **Edit on Desktop** and press **Choose Image…** on the widget.

## Wallpaper

Changing the wallpaper from Settings or `ipc call wallpapers` sets the real desktop
wallpaper with **`awww`** (its daemon is started automatically if needed), and the widgets, menus and Liquid Glass follow.
Light/Dark wallpaper pairs (`name-Light.png` / `name-Dark.png`) are applied the same way. Only if `awww` is missing or
fails are the other tools tried: `swww`, Noctalia, `hyprpaper`, `swaybg`. To use your own command, set
`"wallpaperCmd": "your-command {}"` (`{}` is the image path) in `~/.config/macbar/settings.json`. Animated (video)
wallpapers need `mpvpaper` and `ffmpeg`.

The Liquid Glass refracts your wallpaper, so the shell also needs its file path. It looks, in order, at: the
`wallpaperPath` override in `settings.json`, Noctalia's `settings.toml`, `awww`/`swww query`,
`hyprctl hyprpaper listactive`, and `~/.config/hypr/hyprpaper.conf`. If yours isn't detected (swaybg, wpaperd, a custom
script), either pick a wallpaper in the built-in picker (it remembers the path), or set
`"wallpaperPath": "/path/to/image.png"` in `~/.config/macdock/settings.json`. The picker reads `~/Pictures/Wallpapers`
by default (`wallpaperDir`).

## Where things are stored

| Path | Content |
|---|---|
| `~/.config/macbar/settings.json` | Menu bar settings |
| `~/.config/macdock/settings.json`, `pinned.json` | Dock settings and pinned apps |
| `~/.config/macdock/liquidglass.frag.qsb` | Compiled shader cache |
| `~/.config/macwidgets/settings.json` | Desktop widgets, their placement and the widget size |
| `~/.config/macwidgets/images/` | Pictures used by Image widgets |
| `~/.local/share/pearshell/` | Installer state, `pearshell-update`, backups |
| `~/.cache/macbar/` | Clipboard history helper files (images, timestamps) |
| `~/Pictures/Screenshots` | Default screenshot folder |

Clipboard history is kept on disk (cliphist's database plus `~/.cache/macbar/clip`). Turn it off with `clipHistory: false`
in `~/.config/macbar/settings.json` if you don't want that.

## Fresh Arch install: recommended route

1. `sudo pacman -Syu`, then reboot if the kernel was updated.
2. Install Hyprland **0.55 or newer** and make sure you have a `hyprland.lua` (`hyprctl version` shows the version).
3. Run `bash install.sh` in your clone of this fork and answer yes. It installs every
   dependency (on Arch it can build `yay` for `awww` / `mpvpaper`), starts the Bluetooth, Wi-Fi, power-profile and
   audio services, adds the autostart to `hyprland.lua`, and creates `~/.config/pearshell/env`.
4. Log out and back in (or run `sh ~/.local/bin/pearshell-start`), then run `bash install.sh --doctor` if anything
   looks wrong. On older hardware add `--low-power`.

**Environment variables** (`QS_ICON_THEME`, `QT_QPA_PLATFORM`, `XDG_CURRENT_DESKTOP`, ...): `pearshell-start` sets
sensible ones before it starts the shell, so it works whether it was started by Hyprland, a terminal or a keybind.
Your own go in `~/.config/pearshell/env` (the installer creates it with commented examples, including
`QSG_RHI_BACKEND=opengl`, `QSG_RENDER_LOOP=basic` and `QT_QUICK_BACKEND=software` for old graphics).

**Wallpaper after a reboot:** `awww` forgets its image at every shutdown. PearShell remembers the wallpaper you picked
in the picker and puts it back at login (and `pearshell-start` runs `awww restore` first). Pick a wallpaper once after
updating and it stays.

## Troubleshooting

| Symptom | Check |
|---|---|
| Glass looks flat / "Normal Blur" | `qsb` missing (install `qt6-shadertools`) — the log shows `[macbar-glass] state: failed`. Or ship a prebuilt `liquidglass.frag.qsb` next to `liquidglass.frag`; it is used as a fallback. |
| Glass shows no wallpaper | Wallpaper not detected: see [Wallpaper](#wallpaper). |
| Changing the wallpaper only changes the widgets and menus | `awww` is not installed or its daemon can't start. Install it, or set `wallpaperCmd` (see [Wallpaper](#wallpaper)); the log shows `[wallpaper] error:`. |
| Blank app icons | No Qt icon theme: `pearshell-start` picks your GTK theme or Papirus / WhiteSur / Tela / Adwaita if installed. Otherwise install one (`sudo pacman -S papirus-icon-theme`) or set `QS_ICON_THEME` in `~/.config/pearshell/env`. |
| Wallpaper is gone after a reboot | See [Fresh Arch install](#fresh-arch-install-recommended-route). Check `awww` is installed (`bash install.sh --doctor`) and pick the wallpaper once in the picker. |
| Slow or choppy on an old laptop | `bash install.sh --low-power`, and try `QSG_RHI_BACKEND=opengl` in `~/.config/pearshell/env`. |
| No notifications | Another daemon owns the D-Bus name. Disable it and restart the shell. |
| Window menu actions, Alt+Tab focus, paste-after-pick, Log Out or the floating Settings window do nothing | Not on a Lua-config Hyprland 0.55+: run `hyprctl dispatch 'hl.dsp.no_op()'`. |
| No window previews / glass behind windows | Quickshell built without Hyprland Toplevel Export, or Settings → Dock Behavior → *Live window capture* is off. |
| Bluetooth shows nothing / won't power on | `systemctl status bluetooth` must be active (`sudo systemctl enable --now bluetooth`), `bluetoothctl show` must list a controller, and `rfkill list bluetooth` must not say *Soft blocked: yes* (the switch in Control Center un-blocks it). Pairing a new device: put it in pairing mode, open Control Center → Bluetooth (it scans for 10 s) and click it. |
| PearShell does not start with Hyprland | Hyprland 0.55+ with `hyprland.lua` ignores `hyprland.conf`: the autostart must be in the Lua file (`bash install.sh` puts it there). Test it by hand with `sh ~/.local/bin/pearshell-start`. |
| Log | `qs log` (see `qs --help` for selecting the config). |

## Known issues

**Shell crash with `wl_display#1: error 0: invalid object NNN`.** When a program asks Hyprland for a picture of a window that
closed a moment ago, Hyprland does not create the object it was asked for (`captureToplevel` in `ToplevelExport.cpp`), and ends
the program's connection when that object is cleaned up. PearShell therefore captures windows only while glass is on screen, once
a second. It can still happen when a window closes while a menu, a Dock preview or Mission Control is open; `pearshell-start` then
starts the shell again. Leave **Real-time glass** (Settings → Menu Bar) off: it captures all the time.

**Glitchy window capture** (previews or glass showing a wrong or stale frame): turn off Settings → Dock Behavior →
**Live window capture**.

Reproduced on Hyprland 0.56.2 / Quickshell 0.3.2.

## Credits

MacShell, which nearly all of this is, was created by [Rickky](https://github.com/0-ss) (owner), with
[vSuol](https://github.com/vsoultann) (collaborator), and is MIT licensed; the licence is unchanged in [LICENSE](LICENSE).

- Mission Control: [lucioooofacc](https://github.com/lucioooofacc) ([MacShell PR 80](https://github.com/0-ss/MacShell/pull/80)).
- Password sheet: [Pacorbemo](https://github.com/Pacorbemo) ([MacShell PR 78](https://github.com/0-ss/MacShell/pull/78)).
- Also from pull requests to MacShell that are not merged there yet:
  [ikurnavenkov](https://github.com/ikurnavenkov) (window title bars, minimise, one-time codes, Dock tint),
  [zSnowww](https://github.com/zSnowww) (Wi-Fi and Bluetooth), [Valtterios](https://github.com/Valtterios) (brightness, glass, tray,
  desktop icons), [shuretokki](https://github.com/shuretokki) (tray and Dock settings), [MythosOfs](https://github.com/MythosOfs)
  (Control Center connections), [w4nnnn](https://github.com/w4nnnn) (reminders widget), [freroxx](https://github.com/freroxx)
  (About window) and [VlCTQR](https://github.com/VlCTQR) (calculator).
- The island's behaviour is inspired by [quickshell-dynamic-island](https://github.com/lunanoir21/quickshell-dynamic-island) by
  lunanoir21, its notch look by [macnotch](https://macnotch.web.app). No code was taken from either.

Emoji data from [GitHub gemoji](https://github.com/github/gemoji) (MIT).
