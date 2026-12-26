# Sant Aura

A dark, rounded theme for KDE Plasma 6.8 on Fedora.

![Desktop](screenshots/desktop.jpg)

| App launcher | Login screen (optional) |
|---|---|
| ![App launcher](screenshots/launcher.jpg) | ![Login screen](src/login/preview.png) |

> [!WARNING]
> Use this at your own risk. It is a personal project, tested on one computer only.
> Please read [Risks](#risks) before you install it.

## What you need

- Fedora KDE with **Plasma 6.8** (tested on Fedora 45 with Plasma 6.8.4)
- These packages:

```bash
sudo dnf install git python3 cmake gcc-c++ kdecoration-devel kf6-kcoreaddons-devel qt6-qtbase-devel papirus-icon-theme-dark
```

## Install

```bash
git clone https://github.com/santbohara/SantAura.git
cd SantAura
./install.sh
```

Then log out and in once.

- Do not use `sudo` for `install.sh`.
- Keep the `SantAura` folder. You need it to update and to uninstall.

| Option | What it does |
|---|---|
| `./install.sh --taskbar=left` | Puts the taskbar apps on the left instead of the centre |
| `./install.sh --blur` | Adds a soft blur to the taskbar, popups, desktop menus and [KDE's system apps](#limitations) |
| `./install.sh --normal` | Goes back to the normal look, which is the default |
| `./install.sh --lock-screen=kde` | Keeps KDE's own lock screen. `--lock-screen=theme` brings the theme's back |
| `./install.sh --keep-panel` | Leaves your taskbar as it is |
| `./install.sh --app-style=breeze` | Uses KDE's normal app style, if some apps look wrong |

Log out and in after changing the blur or the lock screen. Updates keep your choice.

### Login screen (optional)

Works only with SDDM, and changes the login screen for **everyone** on the computer.
Run `./install.sh` first, then:

```bash
sudo ./login-screen install
```

## Taskbar

| Command | What it does |
|---|---|
| `santaura-taskbar left` or `center` | Moves the apps |
| `santaura-taskbar reset` | Puts the theme's taskbar back at the bottom, for example after trying another theme |

To move the bar to another side or make it shorter, right-click it and choose
**Show Panel Configuration**. Updates keep what you choose there. **Fit content** makes the bar
shorter only when the apps are on the left (`santaura-taskbar left`).

## Update

Do this too if the rounded window corners or the blur disappear after a system update.

```bash
cd SantAura
git pull
./install.sh
sudo ./login-screen install   # only if you use the login screen
```

## Uninstall

```bash
cd SantAura
sudo ./login-screen remove   # only if you installed the login screen
./uninstall.sh
```

Then log out and in once.

## Limitations

- Made for Fedora KDE. Other distributions are not supported.
- Dark only. There is no light version.
- `--blur` changes only Dolphin, System Settings, Info Center, System Monitor, Discover, and the
  right-click menus of the desktop and taskbar. Message boxes, and menus that open inside a window,
  stay solid. It does not work in apps and menus together with `--app-style=breeze`.
- KDE cannot blur behind a window while it bends. If you use KDE's Wobbly Windows or Magic Lamp
  effect, the blur is missing while you drag or minimise a window.
- Some apps, such as Flatpak and Electron apps, may keep their own look.
- The lock screen works only with Plasma 6.8. With a newer Plasma, KDE's own lock screen is used
  until the theme supports it.
- The login screen's buttons are in English only.
- The login screen has no effect if your computer uses Plasma Login Manager instead of SDDM.

## Risks

- **Your desktop settings change.** Colours, icons, window frame, wallpaper, splash screen,
  lock screen, taskbar and GTK app settings are all replaced. The first install saves a copy in
  `~/.local/share/santaura-dark/backup`. Do not delete it: uninstalling needs it.
- **Your taskbar is rearranged.** The first install moves it to the bottom and adds missing parts.
  Use `--keep-panel` to avoid this.
- **Uninstalling goes back in time.** Your desktop settings return to how they were before the
  first install, so changes you made to them since then are lost.
- **The window frame is compiled on your computer** and loaded by KDE's window manager. A fault
  in it could affect your whole desktop. After a Plasma update that changes KDE's window library,
  KDE's own frame is used until you run `./install.sh` again.
- **`--blur` adds a small helper**, also compiled on your computer. It changes only the apps and
  menus named above, but every Qt app loads it, so a fault in it could stop apps or the desktop
  from opening. After a Qt update it stays off until you run `./install.sh` again.
- **The lock screen is replaced** for your user only. KDE still checks your password. If the
  theme's page cannot be loaded, KDE's own is shown. If you still cannot unlock, see
  [below](#if-something-goes-wrong).
- **The login screen is a system change** and needs your administrator password. If it fails, you
  may not be able to log in the normal way.

Back up your important files first, and do not try this on a computer you cannot afford to repair.

## If something goes wrong

1. Press `Ctrl`+`Alt`+`F3` and log in with your user name and password.
2. Go to the folder you downloaded, for example `cd ~/SantAura`.
3. Run `./uninstall.sh`. If the login screen is the problem, run `sudo ./login-screen remove`.
4. Restart with `systemctl reboot`.

If only the lock screen does not open, you can keep your open apps:

1. Press `Ctrl`+`Alt`+`F3` and log in.
2. Run `loginctl`. Find the line with your user name and `seat0` that is not on `tty3`. Its first
   number is your desktop's session.
3. Run `loginctl unlock-session NUMBER`, then `loginctl activate NUMBER` to go back to your desktop.
4. Run `./install.sh --lock-screen=kde`, then log out and in.

## Disclaimer

This theme is provided as it is, **without any warranty**. You use it at your own risk. The author
is not responsible for lost data, lost settings, a desktop that does not start, or any other damage.

Sant Aura is not made or endorsed by Fedora or KDE. Their names and logos belong to their owners.

## License

[GPL-3.0-or-later](LICENSE)
