var options = {"side": "@panel.taskbar@", "height": @panel.height@, "icon": "@panel.launcherIcon@", "desk": "santaura-show-desktop-symbolic", "clock": 8, "pins": []};
// The taskbar for "Desktop and window layout" in System Settings and for new accounts.
// santaura-taskbar keeps the line above up to date, so switching themes brings the same taskbar back.
var panel = new Panel;
panel.location = "bottom";
panel.height = options.height;
panel.floating = true;

function add(type, group, values) {
    var widget = panel.addWidget("org.kde.plasma." + type);
    if (group) {
        widget.currentConfigGroup = [group];
        Object.keys(values).forEach(function (key) { widget.writeConfig(key, values[key]); });
    }
}

add("kickoff", "General", {icon: options.icon});
add("pager");
if (options.side === "center") { add("panelspacer"); }
add("icontasks", "General", options.pins.length ? {fill: false, launchers: options.pins} : {fill: false});
add("panelspacer");
add("marginsseparator");
add("systemtray");
add("digitalclock", "Appearance", {autoFontAndSize: false, fontSize: options.clock, fontWeight: 500});
add("showdesktop", "General", {icon: options.desk});

desktopsForActivity(currentActivity()).forEach(function (d) {
    d.wallpaperPlugin = "org.kde.image";
});

// The short desktop menu: lock and log out are in the launcher already.
var actions = ConfigFile("plasma-org.kde.plasma.desktop-appletsrc", "ActionPlugins");
var menu = ConfigFile(ConfigFile(actions, "0"), "RightButton;NoModifier");
menu.writeEntry("_lock_screen", false);
menu.writeEntry("_logout", false);
