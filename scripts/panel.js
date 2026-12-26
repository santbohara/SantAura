// Runs inside plasmashell. santaura-taskbar prepends "options":
//   step: "status" | "saved" | "complete" | "sort" | "prepare" | "arrange" | "stretch", side: "left" | "center" | "toggle",
//   look: true to also set height: number, icon: string, desk: string, clock: point size
//   keep: true for an update, so a taskbar of ours stays at the edge and as wide and high as the user made it
// It takes several steps because Plasma places new spacers, drops removed ones and moves items only after a script ends.
(function () {
    var SPACER = "org.kde.plasma.panelspacer";
    var TASKS = ["org.kde.plasma.icontasks", "org.kde.plasma.taskmanager"];
    var LAUNCHERS = ["org.kde.plasma.kickoff", "org.kde.plasma.kicker", "org.kde.plasma.kickerdash"];
    var CLOCKS = ["org.kde.plasma.digitalclock", "org.kde.plasma.analogclock", "org.kde.plasma.fuzzyclock"];
    // The theme's taskbar from left to right; the first name of each is added when none of them is there.
    var ORDER = [LAUNCHERS, ["org.kde.plasma.pager"], TASKS, ["org.kde.plasma.marginsseparator"], ["org.kde.plasma.systemtray"], CLOCKS,
        ["org.kde.plasma.showdesktop"]];
    var result = [];

    function configure(widget, group, values) {
        widget.currentConfigGroup = [group];
        Object.keys(values).forEach(function (key) { widget.writeConfig(key, values[key]); });
        widget.reloadConfig();
    }
    // Only spacers that take all free space are ours to place; one with a fixed size was added by the user.
    function isSpacer(w) {
        if (!w || w.type !== SPACER) { return false; }
        w.currentConfigGroup = ["General"];
        return String(w.readConfig("expanding", true)) !== "false";
    }
    function isTasks(w) { return TASKS.indexOf(w.type) !== -1; }

    function rank(w) { return ORDER.findIndex(function (types) { return types.indexOf(w.type) !== -1; }); }

    // The theme's own taskbar has its launcher icon; another theme's does not.
    function isOurs(panel) {
        return panel.widgets().some(function (w) {
            w.currentConfigGroup = ["General"];
            return LAUNCHERS.indexOf(w.type) !== -1 && w.readConfig("icon", "") === options.icon;
        });
    }

    // Plasma still lists the bars of a display that is unplugged, but crashes when a script asks for their size.
    // They are left alone until the display is back.
    var bars = panels().filter(function (p) { return p.screen >= 0 && p.screen < screenCount && p.widgets().some(isTasks); });

    // The pinned apps; those of an unplugged display only if there is nothing else.
    function pinned() {
        var pins = [];
        bars.concat(panels()).forEach(function (panel) {
            panel.widgets().filter(isTasks).slice(0, pins.length ? 0 : 1).forEach(function (w) {
                w.currentConfigGroup = ["General"];
                pins = [].concat(w.readConfig("launchers", [])).join(",").split(",").filter(String);
            });
        });
        return pins;
    }

    if (options.step === "saved") {
        var own = bars.length && isOurs(bars[0]) ? bars[0] : null;
        print(JSON.stringify({pins: pinned(), edge: own ? own.location : "bottom", width: own && own.lengthMode === "fit" ? "fit" : "fill"}));
        return;
    }

    if (options.step === "complete") {
        var bar = bars[0], pins = options.pins.length ? options.pins : pinned();
        if (!bar) { bar = new Panel; bar.location = "bottom"; }
        if (!options.keep || !isOurs(bar)) {
            if (bar.location !== "bottom" && !panels().some(function (p) { return p.screen === bar.screen && p.location === "bottom"; })) { bar.location = "bottom"; }
            bar.lengthMode = "fill";
        }
        var there = bar.widgets().slice();
        there.forEach(function (w) { if (isSpacer(w) || (!options.keep && w.type === SPACER) || w.type === "org.kde.plasma.minimizeall") { w.remove(); } });
        ORDER.forEach(function (types) {
            if (!there.some(function (w) { return types.indexOf(w.type) !== -1; })) {
                var added = bar.addWidget(types[0]);
                if (types === TASKS && pins.length) { configure(added, "General", {launchers: pins}); }
            }
        });
        print("done");
        return;
    }

    if (options.step === "sort") {
        var first = bars[0];
        var now = first ? first.widgets().slice() : [];
        if (!now.length || now.some(function (w) { return w.index < 0 || isSpacer(w); })) { print("wait"); return; }
        now.sort(function (a, b) { return a.index - b.index; });
        // Widgets the user added, also a second one of a kind, stay behind the item they follow.
        var groups = [{rank: -1, items: []}];
        now.forEach(function (w) {
            var twice = groups.some(function (g) { return g.rank === rank(w); });
            if (rank(w) !== -1 && !twice) { groups.push({rank: rank(w), items: []}); }
            groups[groups.length - 1].items.push(w);
        });
        groups.sort(function (a, b) { return a.rank - b.rank; });
        var wanted = groups.reduce(function (list, g) { return list.concat(g.items); }, []);
        var moved = wanted.filter(function (w, i) { return w.index !== i; }).length;
        wanted.forEach(function (w, i) { if (w.index !== i) { w.index = i; } });
        print(moved ? "wait" : "done");
        return;
    }

    bars.forEach(function (panel) {
        var all = panel.widgets().slice();
        var items = all.filter(function (w) { return w.index >= 0; }).sort(function (a, b) { return a.index - b.index; });
        var fresh = all.filter(function (w) { return w.index < 0; });
        var at = items.findIndex(isTasks);
        if (at === -1) { result.push("wait"); return; }
        var lead = isSpacer(items[at - 1]) ? items[at - 1] : null;
        var trail = isSpacer(items[at + 1]) ? items[at + 1] : null;
        var current = lead ? "center" : "left";

        if (options.step === "status") { result.push(current); return; }

        if (options.step === "prepare") {
            var side = options.side === "toggle" ? (lead ? "left" : "center") : options.side;
            // On the left the app list itself takes the free space, so the bar can also shrink to "Fit content". A spacer would keep it wide.
            var missing = side === "left" ? 0 : (lead ? 0 : 1) + (trail ? 0 : 1);
            if (side === "left") { [lead, trail].filter(Boolean).forEach(function (w) { w.remove(); }); }
            while (missing-- > 0) { panel.addWidget(SPACER); }
            configure(items[at], "General", {fill: side === "left"});
            if (options.look && !(options.keep && isOurs(panel))) { panel.height = options.height; panel.floating = true; }
            all.filter(function () { return options.look; }).forEach(function (w) {
                if (LAUNCHERS.indexOf(w.type) !== -1) { configure(w, "General", {icon: options.icon}); }
                if (w.type === "org.kde.plasma.showdesktop") { configure(w, "General", {icon: options.desk}); }
                if (w.type === "org.kde.plasma.digitalclock") {
                    // Without a saved weight Plasma falls back to an ultra-thin one.
                    configure(w, "Appearance", {autoFontAndSize: false, fontSize: options.clock, fontWeight: 500});
                }
            });
            result.push(side);
            return;
        }

        if (options.step === "stretch") {
            // A spacer keeps the width it had before the move until its setting changes.
            [lead, trail].filter(Boolean).forEach(function (w) {
                configure(w, "General", {expanding: false});
                configure(w, "General", {expanding: true});
            });
            result.push(current);
            return;
        }

        // arrange: new spacers sit at the end until they are moved next to the task list.
        if (fresh.length || (options.side === "left" && (lead || trail))) { result.push("wait"); return; }
        if (options.side === "left") { result.push("left"); return; }
        var before = items.slice(0, lead ? at - 1 : at), after = items.slice(trail ? at + 2 : at + 1);
        while (!lead || !trail) {
            if (!isSpacer(after[after.length - 1])) { result.push("wait"); return; }
            if (!trail) { trail = after.pop(); } else { lead = after.pop(); }
        }
        before.concat([lead, items[at], trail], after).forEach(function (w, i) {
            if (w.index !== i) { w.index = i; }
        });
        result.push(options.side);
    });
    print(result.length ? (result.indexOf("wait") !== -1 ? "wait" : result.join(" ")) : "no-task-manager");
})();
