// Version 3

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.plasma.plasmoid

import ".."

QQC2.CheckBox {
	id: configCheckBox

	property string configKey: ''
	checked: Plasmoid.configuration[configKey]
	onClicked: Plasmoid.configuration[configKey] = !Plasmoid.configuration[configKey]
}
