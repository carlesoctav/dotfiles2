pragma ComponentBehavior: Bound

import QtQuick
import org.kde.plasma.plasma5support as P5Support

P5Support.DataSource {
    id: dataSource

    engine: "executable"
    connectedSources: []

    property var callbacks: ({})
    property int pendingCount: 0
    readonly property bool busy: pendingCount > 0

    function exec(cmd: string, callback: var): void {
        if (cmd in callbacks) {
            return;
        }
        callbacks[cmd] = callback;
        pendingCount += 1;
        dataSource.connectSource(cmd);
    }

    onNewData: function (source, data) {
        const exitCode = data["exit code"];
        const exitStatus = data["exit status"];
        const stdout = data["stdout"];
        const stderr = data["stderr"];

        const cb = callbacks[source];
        delete callbacks[source];
        pendingCount = Math.max(0, pendingCount - 1);
        disconnectSource(source);

        if (typeof cb === "function") {
            cb({
                cmd: source,
                exitCode: exitCode,
                exitStatus: exitStatus,
                stdout: stdout,
                stderr: stderr
            });
        }
    }
}
