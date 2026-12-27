// Puts the Software Center where Plasma's task bar has Discover. Plasma runs
// this once for each user. A list without Discover is the user's own choice
// and stays.
const discover = "applications:org.kde.discover.desktop";
const softwareCenter = "applications:org.zillowe.SoftwareCenter.desktop";
// Plasma's own list, which it does not write down for a user.
const usual = "applications:systemsettings.desktop," + discover +
    ",preferred://filemanager,preferred://browser";

panels().forEach(function (panel) {
    panel.widgetIds.forEach(function (id) {
        const widget = panel.widgetById(id);
        if (!widget || (widget.type !== "org.kde.plasma.icontasks" &&
            widget.type !== "org.kde.plasma.taskmanager")) {
            return;
        }
        widget.currentConfigGroup = ["General"];
        const launchers = String(widget.readConfig("launchers", usual)).split(",");
        const at = launchers.indexOf(discover);
        if (at < 0) {
            return;
        }
        if (launchers.includes(softwareCenter)) {
            launchers.splice(at, 1);
        } else {
            launchers[at] = softwareCenter;
        }
        widget.writeConfig("launchers", launchers.join(","));
        widget.reloadConfig();
    });
});
