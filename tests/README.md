# Tests

For people who change the theme. Each test runs in a hidden Plasma session with its own
home folder, so your real desktop is not touched. Build the theme once first, and use a new,
empty folder for each test:

    python3 build.py
    tests/session.sh /tmp/santaura-test-1 tests/cycle.sh

| Test | Checks |
|---|---|
| `cycle.sh` | Install, update and uninstall |
| `switch.sh themes`, `switch.sh repair` * | Trying another global theme, and repairing the taskbar |
| `edges.sh`, `displays.sh` ** | Taskbar at each screen edge, and with two displays |
| `look.sh left`, `popups.sh`, `menu.sh`, `icons.sh` | Taskbar, popups, desktop menu and icons |
| `settings.sh union`, `apps.sh`, `fields.sh` | System Settings, common apps and text fields |
| `splash.sh` | Splash screen |
| `gtk.sh`, `gtk_buttons.sh`, `gtk_firefox.sh` * | GTK apps |
| `frame.sh`, `frame_stress.sh`, `frame_scale.sh 1.5` * | Window frame |
| `blur.sh options`, `blur.sh apps` *, `blur.sh menus` * | `--blur` and `--normal` |
| `frame_missing.sh` | What happens when the window frame cannot be built |
| `login.sh`, `login.sh plain`, `login_many.sh 1.5` | Login screen, with a stand-in for the login service |
| `lock.sh use`, `open`, `quick`, `wrong`, `broken`, `settings`, `displays` ** | Lock screen; start it with `lock_session.sh` instead |

Put `FRAME=1` in front of the tests marked with *, and `DISPLAYS=2` in front of those marked with **.

`lock_session.sh` really locks the hidden session. It needs the package `bubblewrap` and uses a
stand-in for the password check, so your own password is never asked for:

    tests/lock_session.sh /tmp/santaura-test-2 tests/lock.sh use

`tests/login_install.sh` and `tests/svg_check.py` run on their own, without a session.
