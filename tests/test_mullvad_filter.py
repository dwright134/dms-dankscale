#!/usr/bin/env python3
"""Run the dropdown filter and exit-node model against mock tailscale status JSON."""

import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile


repo = Path(__file__).resolve().parents[1]
quickshell = shutil.which("qs") or shutil.which("quickshell")
if not quickshell:
    raise SystemExit("Quickshell is required to run this test")


def peer(name, suffix="example.ts.net", **fields):
    return {"ID": name, "DNSName": f"{name}.{suffix}.", "Online": True, **fields}


peers = {
    "workstation": peer("workstation"),
    "laptop": peer("laptop", Online=False),
    "home-exit": peer("home-exit", ExitNodeOption=True),
}
for index in range(550):
    name = f"relay-{index:03}"
    peers[name] = peer(name, "MULLVAD.ts.net", ExitNodeOption=index != 0)

fixture = {"Self": peer("local"), "Peer": peers}
widget = (repo / "Tailscale.qml").read_text()
start = widget.index("    readonly property var popoutDevices:")
dropdown_model = widget[start:widget.index("\n\n", start)].replace("TailscaleService.", "service.")
settings = "\n".join(
    line for line in widget.splitlines()
    if line.startswith(("    readonly property bool showOffline:", "    readonly property bool hideMullvad:"))
)
service = (repo / "services/TailscaleService.qml").read_text()
start = service.index("    function _mapDevice(")
map_device = service[start:service.index("    function _handleStatus(", start)]
service_models = "\n".join(
    line for line in service.splitlines()
    if line.startswith(("    readonly property var allDevices:", "    readonly property var exitNodeCandidates:"))
)

qml = """
import QtQuick
import Quickshell

ShellRoot {
    id: root
    property var pluginData: ({})
""" + settings + "\n" + dropdown_model + """
    QtObject {
        id: service
        property var fixture: """ + json.dumps(fixture) + """
        readonly property var selfDevice: _mapDevice(fixture.Self, null, true)
        readonly property var peers: Object.values(fixture.Peer).map(node => _mapDevice(node, null, false))
""" + service_models + "\n" + map_device + """
    }

    function check(settings, expectedCount, expectedOrdinaryDevices) {
        pluginData = settings;
        const names = popoutDevices.map(d => d.name);
        return names.length === expectedCount &&
            expectedOrdinaryDevices.every(name => names.includes(name)) &&
            service.exitNodeCandidates.length === 550 &&
            service.exitNodeCandidates.some(d => d.name === "home-exit") &&
            service.exitNodeCandidates.some(d => d.name === "relay-549");
    }

    Timer {
        interval: 1
        running: true
        onTriggered: {
            const ordinaryDevices = ["local", "workstation", "laptop", "home-exit"];
            const onlineDevices = ["local", "workstation", "home-exit"];
            const passed = root.check({}, 554, ordinaryDevices) &&
                root.check({hideMullvad: true}, 4, ordinaryDevices) &&
                root.check({showOffline: false}, 553, onlineDevices) &&
                root.check({hideMullvad: true, showOffline: false}, 3, onlineDevices);
            console.warn(passed ? "MULLVAD_FILTER_PASS" : "MULLVAD_FILTER_FAIL");
            Qt.exit(passed ? 0 : 1);
        }
    }
}
"""

with tempfile.TemporaryDirectory(prefix="dankscale-mullvad-test-") as directory:
    config = Path(directory) / "shell.qml"
    config.write_text(qml)
    result = subprocess.run(
        [quickshell, "--no-color", "-p", str(config)],
        env={**os.environ, "QT_QPA_PLATFORM": "offscreen"},
        capture_output=True,
        text=True,
        timeout=15,
    )
    output = result.stdout + result.stderr
    if result.returncode or "MULLVAD_FILTER_PASS" not in output:
        raise SystemExit(output)
    print("PASS 554 devices unfiltered, 4 without Mullvad, 3 online without Mullvad.")
    print("PASS all 550 eligible exit nodes remain available in every case.")
