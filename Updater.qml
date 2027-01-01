import QtQuick
import Quickshell
import Quickshell.Io

// Backs the settings modal's About page. hooks/update.sh does the git work;
// this runs it, loads the new release in place, and goes back to the old one
// if it doesn't load (Quickshell keeps the running one on screen until then).
Scope {
    id: updater

    // The SettingsModal whose About page shows the state.
    property var modal
    readonly property string repoWeb: "https://github.com/D3m0nZOnFire/omarchy-dashboard"
    property string verName: ""
    property string verAbout: ""
    property string _previous: ""   // commit to go back to while an update loads

    function checkForUpdate() { _run("checking", ["check"]) }
    function runUpdate() {
        if (modal.latestVersion === "" || proc.running) return
        Quickshell.watchFiles = false   // or it reloads on half the files
        _run("updating", ["apply", modal.latestVersion])
    }
    // The only step that needs a terminal: a release with a new package.
    function installPackages() {
        Quickshell.execDetached(["omarchy-launch-floating-terminal-with-presentation",
            "omarchy pkg add " + modal.updateDetails.join(" ") + " && qs -c dashboard ipc call dashboard update"])
    }

    function _run(state, args) {
        if (proc.running) return
        if (state !== "") { modal.updateState = state; modal.updateDetails = []; modal.updateError = "" }
        proc.command = ["bash", Quickshell.shellPath("hooks/update.sh")].concat(args)
        proc.running = true
    }
    function _fail(message) {
        Quickshell.watchFiles = true
        modal.updateError = message
        modal.updateState = "error"
    }
    function _finished(text) {
        var got = {}
        text.split("\n").forEach(l => {
            var i = l.indexOf(" "), key = i < 0 ? l : l.slice(0, i)
            if (key !== "") (got[key] = got[key] || []).push(i < 0 ? "" : l.slice(i + 1))
        })
        switch (proc.command[2]) {
        case "version":
            verName = got.ver ? got.ver[0] : "?"
            verAbout = got.about ? got.about[0] : ""
            if (got.updated) { modal.updateState = "updated"; modal.open("about") }
            return
        case "check":
            if (got.error) return _fail(got.error[0])
            modal.latestVersion = got.new ? got.new[0] : ""
            modal.updateDetails = got.log || []
            modal.updateState = got.new ? "available" : "uptodate"
            return
        case "apply":
            if (got.ok) { _previous = got.ok[0]; Quickshell.reload(true); return }
            if (got.packages) { modal.updateDetails = got.packages[0].split(" "); modal.updateState = "packages" }
            else if (got.blocked) { modal.updateDetails = got.blocked; modal.updateState = "blocked" }
            else return _fail(got.error ? got.error[0] : "The update didn't finish. Nothing was changed.")
            Quickshell.watchFiles = true
            return
        case "undo":
            if (got.error) return _fail(modal.latestVersion + " didn't load, and going back failed. Re-run the install command from the README.")
            _fail(modal.latestVersion + " didn't load, so it was undone. You're still on " + verName + ".")
        }
    }

    Process {
        id: proc
        stdout: StdioCollector { id: out }
        onExited: Qt.callLater(() => updater._finished(out.text))
    }
    Connections {
        target: Quickshell
        function onReloadFailed() {
            if (updater._previous === "") return
            Quickshell.inhibitReloadPopup()
            var back = updater._previous
            updater._previous = ""
            Quickshell.watchFiles = false
            updater._run("", ["undo", back])
        }
    }
    Component.onCompleted: _run("", ["version"])
}
