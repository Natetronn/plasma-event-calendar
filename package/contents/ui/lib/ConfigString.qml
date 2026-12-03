// Version 3

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.plasma.plasmoid

QQC2.TextField {
	id: configString
	Layout.fillWidth: true

	property string configKey: ''
	property alias value: configString.text
	ConfigBinding { id: cfg; owner: configString; key: configString.configKey }
	readonly property string configValue: configKey ? ("" + cfg.value) : ""
	onConfigValueChanged: {
		if (!configString.focus && value != configValue) {
			value = configValue
		}
	}
	property string defaultValue: ""

	text: configString.configValue
	onTextChanged: {
		if (configKey && value != configValue) {
			cfg.write(value)
		}
	}

	QQC2.ToolButton {
		icon.name: "edit-clear"
		onClicked: configString.value = defaultValue

		anchors.top: parent.top
		anchors.right: parent.right
		anchors.bottom: parent.bottom

		width: height
	}
}
