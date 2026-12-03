import QtQuick
import qs.Common
import qs.DCommon.Widgets

Rectangle {
    id: root

    property var device: null
    property bool compact: false
    property bool highlighted: false
    property bool showDetails: false
    property bool hasCopyOptions: false

    property bool sendHovered: false

    signal activated
    signal copyOptions
    signal send

    readonly property bool canSend: TailscaleService.canSendToDevice(device)

    readonly property bool isOnline: device?.online ?? false
    readonly property bool isExitActive: device != null && !(device?.isSelf ?? false) && TailscaleService.isExitNodeSelected(device)
    readonly property bool canSelectExitNode: !!device && !device.isSelf && device.exitNodeOption && !!(device.ip || device.dnsName)

    height: compact ? 44 : 56
    radius: Theme.cornerRadius
    color: (highlighted || hoverArea.containsMouse || root.sendHovered || exitState.containsMouse) ? Theme.surfaceHover : "transparent"

    Rectangle {
        id: statusDot
        anchors.left: parent.left
        anchors.leftMargin: Theme.spacingM
        anchors.verticalCenter: parent.verticalCenter
        width: 8
        height: 8
        radius: 4
        color: root.isOnline ? Theme.success : Theme.outlineButton
    }

    DIcon {
        id: osIcon
        anchors.left: statusDot.right
        anchors.leftMargin: Theme.spacingM
        anchors.verticalCenter: parent.verticalCenter
        name: root.device?.mullvad ? "vpn_lock" : TailscaleService.osIcon(root.device?.os ?? "")
        size: Theme.iconSize - 4
        color: Theme.surfaceVariantText
    }

    Column {
        anchors.left: osIcon.right
        anchors.leftMargin: Theme.spacingM
        anchors.right: badges.left
        anchors.rightMargin: Theme.spacingM
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        StyledText {
            width: parent.width
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: (root.device?.name ?? "") + (root.device?.isSelf ? "  (this device)" : "")
            font.pixelSize: Theme.fontSizeMedium
            font.weight: Font.Medium
        }

        StyledText {
            width: parent.width
            elide: Text.ElideRight
            textFormat: Text.PlainText
            visible: text.length > 0
            text: {
                const d = root.device;
                if (!d)
                    return "";
                let s = d.ip || d.dnsName || "";
                if (!root.compact && d.owner && !d.isSelf)
                    s += " • " + d.owner;
                if (!d.online) {
                    const seen = TailscaleService.relTime(d.lastSeen);
                    s += seen ? " • last seen " + seen : " • offline";
                }
                return s;
            }
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
        }
    }

    // Status markers (subnet / exit node) — placed before the action icons so
    // the icons keep a stable position regardless of which markers are present.
    Row {
        id: badges
        // Keep badge actions above the row's copy handler.
        z: 1
        anchors.right: copyIcon.left
        anchors.rightMargin: Theme.spacingS
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.spacingXS

        Rectangle {
            visible: root.showDetails && (root.device?.routes?.length ?? 0) > 0
            anchors.verticalCenter: parent.verticalCenter
            height: 20
            width: routesText.width + Theme.spacingM
            radius: 10
            color: Theme.surfaceVariantAlpha

            StyledText {
                id: routesText
                anchors.centerIn: parent
                text: "subnet " + (root.device?.routes ?? []).join(", ")
                font.pixelSize: Theme.fontSizeSmall - 1
                color: Theme.surfaceVariantText
            }
        }

        Rectangle {
            id: exitBadge
            objectName: "exitNodeBadge"
            visible: (root.device?.exitNodeOption ?? false) || root.isExitActive
            anchors.verticalCenter: parent.verticalCenter
            height: 20
            width: exitText.width + Theme.spacingM
            radius: 10
            color: root.isExitActive ? Theme.primary : Theme.surfaceVariantAlpha

            StyledText {
                id: exitText
                anchors.centerIn: parent
                text: root.isExitActive ? "exit • active" : "exit node"
                font.pixelSize: Theme.fontSizeSmall - 1
                color: root.isExitActive ? Theme.primaryText : Theme.surfaceVariantText
            }

            StateLayer {
                id: exitState
                enabled: root.canSelectExitNode || root.isExitActive
                disabled: TailscaleService.busy
                stateColor: root.isExitActive ? Theme.primaryText : Theme.primary
                tooltipText: root.isExitActive ? "Stop using exit node" : "Use as exit node"
                onClicked: {
                    if (!disabled)
                        TailscaleService.selectExitNode(root.device, true);
                }
            }
        }
    }

    DActionButton {
        id: copyIcon
        z: 1
        anchors.right: root.canSend ? sendButton.left : parent.right
        anchors.rightMargin: root.canSend ? Theme.spacingXS : Theme.spacingM
        anchors.verticalCenter: parent.verticalCenter
        iconName: "content_copy"
        buttonSize: root.compact ? 28 : 32
        tooltipText: root.hasCopyOptions ? "Copy options" : "Copy address"
        onClicked: root.hasCopyOptions ? root.copyOptions() : root.activated()
    }

    MouseArea {
        id: hoverArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: root.hasCopyOptions ? Qt.LeftButton | Qt.RightButton : Qt.LeftButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton)
                root.copyOptions();
            else
                root.activated();
        }
    }

    DActionButton {
        id: sendButton
        visible: root.canSend
        anchors.right: parent.right
        anchors.rightMargin: Theme.spacingM
        anchors.verticalCenter: parent.verticalCenter
        buttonSize: root.compact ? 28 : 32
        iconName: "upload_file"
        iconColor: Theme.primary
        tooltipText: "Send files"
        onEntered: root.sendHovered = true
        onExited: root.sendHovered = false
        onClicked: root.send()
    }
}
