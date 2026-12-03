// Version 3

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.plasma.plasmoid

import ".."

QQC2.CheckBox {
	id: configCheckBox

	property string configKey: ''
	ConfigBinding { id: cfg; owner: configCheckBox; key: configCheckBox.configKey }
	checked: !!cfg.value
	onClicked: cfg.write(!cfg.value)
}
