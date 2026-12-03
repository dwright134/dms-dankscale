import QtQuick
import QtQuick.Controls
import QtQml.Models
import qs.Common
import qs.DCommon.Widgets
import "../services/TailscaleModel.js" as Model

FocusScope {
    id: browser

    property bool compact: false
    property bool showOffline: true
    property bool mullvadExpanded: false
    signal sendRequested(var device)

    readonly property string query: search.text.trim().toLowerCase()
    readonly property var devices: TailscaleService.allDevices.filter(device =>
        !device.mullvad && (showOffline || device.online) && Model.matchesDevice(device, query))
    readonly property var mullvad: TailscaleService.mullvadDevices.filter(device =>
        (showOffline || device.online) && Model.matchesDevice(device, query))
    readonly property var rows: {
        if (!mullvad.length)
            return devices;
        const header = { id: "mullvad-group", groupHeader: true };
        return devices.concat([header], (query ? !searchFolded : mullvadExpanded) ? mullvad : []);
    }

    function focusSearch() {
        search.forceActiveFocus();
    }

    function resetSearch() {
        search.text = "";
        mullvadExpanded = false;
        deviceList.resetPosition();
        copyMenu.close();
    }

    function activate(device) {
        if (!device)
            return;
        if (device.groupHeader)
            browser.toggleGroup();
        else
            TailscaleService.copyDevice(device);
    }

    function toggleGroup() {
        // When a search first reveals the group, the user can still fold it.
        if (query)
            searchFolded = !searchFolded;
        else
            mullvadExpanded = !mullvadExpanded;
    }

    property bool searchFolded: false
    onQueryChanged: {
        searchFolded = false;
        deviceList.resetPosition();
    }

    function handleKeys(event) {
        if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
            if (!rows.length)
                return;
            const delta = event.key === Qt.Key_Down ? 1 : -1;
            const index = deviceList.currentIndex < 0 && delta < 0 ? rows.length - 1
                : Math.max(0, Math.min(rows.length - 1, deviceList.currentIndex + delta));
            deviceList.select(index);
            deviceList.positionViewAtIndex(index, ListView.Contain);
            deviceList.savedY = deviceList.contentY - deviceList.originY;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            activate(deviceList.currentIndex < 0
                ? (rows.find(device => !device.groupHeader) || rows[0])
                : rows[deviceList.currentIndex]);
        } else if (event.key === Qt.Key_Menu || (event.key === Qt.Key_F10 && (event.modifiers & Qt.ShiftModifier))) {
            const row = deviceList.itemAtIndex(deviceList.currentIndex)?.item;
            const device = rows[deviceList.currentIndex];
            if (!row || !device || device.groupHeader)
                return;
            openCopyMenu(device, row);
        } else if (event.key === Qt.Key_Escape && query) {
            search.text = "";
        } else {
            return;
        }
        event.accepted = true;
    }

    Item {
        id: searchKeys
        Keys.onPressed: event => browser.handleKeys(event)
    }

    DTextField {
        id: search
        width: parent.width
        leftIconName: "search"
        showClearButton: true
        placeholderText: "Find a device…"
        ignoreUpDownKeys: true
        keyForwardTargets: [searchKeys]
    }

    StyledRect {
        anchors.top: search.bottom
        anchors.topMargin: Theme.spacingS
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHigh

        ListView {
            id: deviceList
            anchors.fill: parent
            anchors.margins: Theme.spacingXS
            clip: true
            spacing: Theme.spacingXS
            model: browser.rows
            reuseItems: true
            boundsBehavior: Flickable.StopAtBounds
            currentIndex: -1

            property string selectedId: ""
            property real savedY: 0

            function resetPosition() {
                selectedId = "";
                savedY = 0;
                currentIndex = -1;
                positionViewAtBeginning();
            }

            function select(index) {
                currentIndex = index;
                selectedId = browser.rows[index]?.id || "";
            }

            onContentYChanged: {
                if (moving || dragging)
                    savedY = contentY - originY;
            }

            onModelChanged: Qt.callLater(() => {
                deviceList.forceLayout();
                deviceList.currentIndex = deviceList.selectedId
                    ? browser.rows.findIndex(device => device.id === deviceList.selectedId) : -1;
                deviceList.contentY = deviceList.originY
                    + Math.min(deviceList.savedY, Math.max(0, deviceList.contentHeight - deviceList.height));
            })

            ScrollBar.vertical: ScrollBar {
                onPressedChanged: {
                    if (!pressed)
                        deviceList.savedY = deviceList.contentY - deviceList.originY;
                }
            }

            delegate: Loader {
                id: row
                required property var modelData
                required property int index
                width: ListView.view.width
                readonly property bool highlighted: index === deviceList.currentIndex
                sourceComponent: modelData.groupHeader ? foldHeader : deviceRow

                Component {
                    id: foldHeader
                    DButton {
                        width: row.width
                        text: "Mullvad exit nodes (" + browser.mullvad.length + ")"
                        iconName: (browser.query ? !browser.searchFolded : browser.mullvadExpanded)
                            ? "expand_less" : "expand_more"
                        backgroundColor: row.highlighted ? Theme.surfaceHover : Theme.surfaceContainerHighest
                        onClicked: browser.toggleGroup()
                    }
                }

                Component {
                    id: deviceRow
                    DeviceRow {
                        id: peerRow
                        width: row.width
                        device: row.modelData
                        compact: browser.compact
                        showDetails: !browser.compact
                        highlighted: row.highlighted
                        hasCopyOptions: true
                        onActivated: browser.activate(device)
                        onCopyOptions: browser.openCopyMenu(device, peerRow)
                        onSend: browser.sendRequested(device)
                    }
                }
            }
        }

        StyledText {
            visible: browser.rows.length === 0
            anchors.centerIn: parent
            text: browser.query ? "No matching devices"
                : (TailscaleService.peersReady || TailscaleService.daemonDown || TailscaleService.tailscaleMissing
                    ? "No devices" : "Loading devices…")
            color: Theme.surfaceVariantText
        }
    }

    function openCopyMenu(device, row) {
        copyMenu.device = device;
        const point = row.mapToItem(browser, row.width - copyMenu.width, row.height);
        copyMenu.popup(browser, Math.max(0, point.x),
            Math.max(0, Math.min(point.y, browser.height - copyMenu.height)));
    }

    Menu {
        id: copyMenu
        property var device: null
        width: 220
        padding: Theme.spacingXS
        background: Rectangle {
            radius: Theme.cornerRadius
            color: Theme.surfaceContainerHighest
            border.color: Theme.outlineMedium
        }

        Instantiator {
            model: copyMenu.device ? [
                { label: "Copy hostname", value: copyMenu.device.hostName },
                { label: "Copy MagicDNS name", value: copyMenu.device.dnsName },
                { label: "Copy IPv4 address", value: copyMenu.device.ips?.find(ip => !ip.includes(":")) },
                { label: "Copy IPv6 address", value: copyMenu.device.ips?.find(ip => ip.includes(":")) }
            ].filter(option => option.value) : []

            delegate: MenuItem {
                id: option
                required property var modelData
                text: modelData.label
                leftPadding: Theme.spacingM
                rightPadding: Theme.spacingM
                contentItem: StyledText {
                    text: option.text
                    verticalAlignment: Text.AlignVCenter
                    color: Theme.surfaceText
                }
                background: Rectangle {
                    radius: Theme.cornerRadius
                    color: option.highlighted ? Theme.surfaceHover : "transparent"
                }
                onTriggered: TailscaleService.copyText(modelData.value)
            }
            onObjectAdded: (index, item) => copyMenu.insertItem(index, item)
            onObjectRemoved: (index, item) => copyMenu.removeItem(item)
        }
    }
}
