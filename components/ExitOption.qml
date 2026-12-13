import QtQuick
import qs.Common
import qs.DCommon.Widgets

Rectangle {
    id: opt

    property string title: ""
    property string subtitle: ""
    property bool selected: false
    property bool dimmed: false
    property bool highlighted: false
    property string leadingIcon: selected ? "radio_button_checked" : "radio_button_unchecked"
    property string leadingText: ""
    property string trailingIcon: ""
    property real indent: 0

    signal activated

    width: parent ? parent.width : 0
    height: 52
    radius: Theme.cornerRadius
    color: optArea.containsMouse || highlighted ? Theme.surfaceHover : (selected ? Theme.primaryPressed : "transparent")

    Item {
        id: leading
        anchors.left: parent.left
        anchors.leftMargin: Theme.spacingM + opt.indent
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.iconSize
        height: width

        StyledText {
            anchors.centerIn: parent
            visible: opt.leadingText !== ""
            text: opt.leadingText
            textFormat: Text.PlainText
            font.pixelSize: Theme.iconSize - 2
        }

        DIcon {
            anchors.centerIn: parent
            visible: opt.leadingText === ""
            name: opt.leadingIcon
            size: Theme.iconSize - 2
            color: opt.selected ? Theme.primary : Theme.surfaceVariantText
        }
    }

    Column {
        anchors.left: leading.right
        anchors.leftMargin: Theme.spacingM
        anchors.right: trailing.left
        anchors.rightMargin: Theme.spacingS
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1
        opacity: opt.dimmed ? 0.5 : 1

        StyledText {
            width: parent.width
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: opt.title
            font.weight: Font.Medium
        }

        StyledText {
            width: parent.width
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: opt.subtitle
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
        }
    }

    DIcon {
        id: trailing
        anchors.right: parent.right
        anchors.rightMargin: Theme.spacingM
        anchors.verticalCenter: parent.verticalCenter
        visible: opt.trailingIcon !== ""
        width: visible ? implicitWidth : 0
        name: opt.trailingIcon
        size: Theme.iconSize - 2
        color: opt.selected ? Theme.primary : Theme.surfaceVariantText
    }

    MouseArea {
        id: optArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: opt.activated()
    }
}
