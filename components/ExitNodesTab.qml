import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../services/TailscaleModel.js" as Model

Item {
    id: tab

    property bool mullvadOpen: false

    function openMullvad() {
        mullvadOpen = true;
        mullvadPicker.reset("");
        mullvadPicker.focusSearch();
    }

    StyledText {
        id: introText
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        text: "Route all internet traffic through a device on your tailnet."
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    StyledRect {
        id: optionsCard
        anchors.top: introText.bottom
        anchors.topMargin: Theme.spacingM
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: togglesCard.top
        anchors.bottomMargin: Theme.spacingM
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHigh

        MullvadPicker {
            id: mullvadPicker
            visible: tab.mullvadOpen
            anchors.fill: parent
            anchors.margins: Theme.spacingS
            onBack: tab.mullvadOpen = false
        }

        DFlickable {
            visible: !tab.mullvadOpen
            anchors.fill: parent
            anchors.margins: Theme.spacingS
            clip: true
            contentHeight: optCol.height

            Column {
                id: optCol
                width: parent.width
                spacing: Theme.spacingXS

                ExitOption {
                    title: "None"
                    subtitle: "Route traffic directly (no exit node)"
                    selected: TailscaleService.noExitNodeSelected
                    onActivated: TailscaleService.setExitNode("", "")
                }

                Repeater {
                    model: TailscaleService.exitNodeCandidates

                    ExitOption {
                        required property var modelData
                        title: modelData.name
                        subtitle: modelData.ip + (modelData.online ? "" : " • offline")
                        dimmed: !modelData.online
                        selected: TailscaleService.isExitNodeSelected(modelData)
                        onActivated: TailscaleService.selectExitNode(modelData)
                    }
                }

                ExitOption {
                    visible: TailscaleService.mullvadDevices.length > 0
                    title: "Mullvad VPN"
                    subtitle: TailscaleService.activeMullvadNode
                        ? TailscaleService.activeMullvadNode.name
                        : Model.countLabel(TailscaleService.mullvadCountries.length, "country", "countries")
                            + " • " + Model.countLabel(TailscaleService.mullvadDevices.length, "server", "servers")
                    selected: !!TailscaleService.activeMullvadNode
                    trailingIcon: "chevron_right"
                    onActivated: tab.openMullvad()
                }

                StyledText {
                    visible: TailscaleService.exitNodeCandidates.length === 0 && TailscaleService.mullvadDevices.length === 0
                    text: "No devices on your tailnet offer an exit node"
                    color: Theme.surfaceVariantText
                }
            }
        }
    }

    StyledRect {
        id: togglesCard
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: togglesCol.height + Theme.spacingS * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHigh

        Column {
            id: togglesCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Theme.spacingS
            anchors.rightMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spacingXS

            DToggle {
                width: parent.width
                text: "Allow local network access"
                description: "Keep direct access to your LAN while using an exit node"
                checked: TailscaleService.exitNodeAllowLan
                onToggled: checked => TailscaleService.setExitNodeAllowLan(checked)
            }

            DToggle {
                width: parent.width
                text: "Run this device as an exit node"
                description: "Let other tailnet devices route their internet traffic through this machine"
                checked: TailscaleService.advertisesExitNode
                onToggled: checked => TailscaleService.setAdvertiseExitNode(checked)
            }
        }
    }
}
