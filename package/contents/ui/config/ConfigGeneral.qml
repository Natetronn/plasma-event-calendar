import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid

import ".."
import "../lib"

ConfigPage {
	id: page

	readonly property string localeTimeFormat: Qt.locale().timeFormat(Locale.ShortFormat)
	readonly property string localeDateFormat: Qt.locale().dateFormat(Locale.ShortFormat)
	readonly property string line1TimeFormat: clockTimeFormat.value || localeTimeFormat
	readonly property string line2TimeFormat: clockTimeFormat2.value || localeDateFormat

	property string timeFormat24hour: 'hh:mm'
	property string timeFormat12hour: 'h:mm AP'

	property bool showDebug: page.cfgGet('debugging')
	property int indentWidth: 24

	// Plasma's own volume shortcuts, which show its on-screen display. (dbus-send ships with
	// D-Bus everywhere; "qdbus" is "qdbus6" on many Plasma 6 systems.)
	readonly property string volumeUpCommand: 'dbus-send --session --dest=org.kde.kglobalaccel /component/kmix org.kde.kglobalaccel.Component.invokeShortcut string:increase_volume'
	readonly property string volumeDownCommand: 'dbus-send --session --dest=org.kde.kglobalaccel /component/kmix org.kde.kglobalaccel.Component.invokeShortcut string:decrease_volume'
	// 'none' | 'volume' | 'custom', worked out from what's saved.
	readonly property string wheelMode: {
		if (page.cfgGet('clockMouseWheel') !== 'RunCommands') {
			return 'none'
		}
		if (page.cfgGet('clockMouseWheelUp') === volumeUpCommand && page.cfgGet('clockMouseWheelDown') === volumeDownCommand) {
			return 'volume'
		}
		return 'custom'
	}



	//---

	QQC2.Label {
		Layout.fillWidth: true
		wrapMode: Text.Wrap
		opacity: 0.7
		text: i18n("These settings are for the clock shown when the widget is in a panel.")
	}

	// What the panel clock looks like with the settings below (a panel is about this tall).
	Rectangle {
		id: preview
		Layout.fillWidth: true
		Layout.preferredHeight: previewColumn.implicitHeight + Kirigami.Units.largeSpacing * 3
		radius: Kirigami.Units.cornerRadius
		color: Qt.alpha(Kirigami.Theme.textColor, 0.06)
		border.width: 1
		border.color: Qt.alpha(Kirigami.Theme.textColor, 0.15)

		property date now: new Date()
		readonly property bool showLine2: page.cfgGet('clockShowLine2')
		readonly property int panelHeight: Math.max(page.cfgGet('clockMaxHeight'), Math.round(Kirigami.Units.gridUnit * 2.4))
		readonly property real ratio: page.cfgGet('clockLine2HeightRatio')
		readonly property string family: page.cfgGet('clockFontFamily') || Kirigami.Theme.defaultFont.family

		Timer {
			interval: 1000
			running: true
			repeat: true
			onTriggered: preview.now = new Date()
		}

		Column {
			id: previewColumn
			anchors.centerIn: parent
			spacing: 0

			QQC2.Label {
				anchors.horizontalCenter: parent.horizontalCenter
				text: Qt.formatDateTime(preview.now, page.line1TimeFormat)
				font.family: preview.family
				font.weight: page.cfgGet('clockLineBold1') ? Font.Bold : Font.Normal
				font.pointSize: -1
				font.pixelSize: Math.round(preview.showLine2 ? preview.panelHeight * (1 - preview.ratio) : preview.panelHeight * 0.71)
			}
			QQC2.Label {
				visible: preview.showLine2
				anchors.horizontalCenter: parent.horizontalCenter
				text: Qt.formatDateTime(preview.now, page.line2TimeFormat)
				font.family: preview.family
				font.weight: page.cfgGet('clockLineBold2') ? Font.Bold : Font.Normal
				font.pointSize: -1
				font.pixelSize: Math.round(preview.panelHeight * preview.ratio)
			}
		}
	}
	ColumnLayout {
		HeaderText {
			text: i18n("Time Format")
			level: 3
		}

		LinkText {
			text: '<a href="https://doc.qt.io/qt-6/qml-qtqml-qt.html#formatDateTime-method">' + i18n("Time Format Documentation") + '</a>'
		}

		// Labels in one column, the controls lined up in the other.
		GridLayout {
			Layout.fillWidth: true
			columns: 2
			columnSpacing: Kirigami.Units.largeSpacing
			rowSpacing: Kirigami.Units.smallSpacing

			component RowLabel: QQC2.Label {
				Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
				opacity: 0.8
			}

			RowLabel { text: i18n("Font:") }
			ConfigFontFamily {
				id: clockFontFamily
				configKey: 'clockFontFamily'
			}

			// Line 1
			RowLabel {
				text: i18n("Line 1:")
				Layout.topMargin: Kirigami.Units.largeSpacing
			}
			RowLayout {
				Layout.fillWidth: true
				Layout.topMargin: Kirigami.Units.largeSpacing
				ConfigString {
					id: clockTimeFormat
					configKey: 'clockTimeFormat1'
					placeholderText: localeTimeFormat
				}
				QQC2.Label {
					text: Qt.formatDateTime(new Date(), line1TimeFormat)
					opacity: 0.8
				}
			}

			RowLabel { text: i18n("Presets:") }
			Flow {
				Layout.fillWidth: true
				spacing: Kirigami.Units.smallSpacing
				QQC2.Button {
					text: Qt.formatDateTime(new Date(), timeFormat12hour)
					onClicked: clockTimeFormat.value = timeFormat12hour
				}
				QQC2.Button {
					text: Qt.formatDateTime(new Date(), timeFormat24hour)
					onClicked: clockTimeFormat.value = timeFormat24hour
				}
				QQC2.Button {
					property string dateFormat: Qt.locale().timeFormat(Locale.ShortFormat).replace('mm', 'mm:ss')
					text: Qt.formatDateTime(new Date(), dateFormat)
					onClicked: clockTimeFormat.value = dateFormat
				}
				QQC2.Button {
					property string dateFormat: 'MMM d, ' + Qt.locale().timeFormat(Locale.ShortFormat)
					text: Qt.formatDateTime(new Date(), dateFormat)
					onClicked: clockTimeFormat.value = dateFormat
				}
			}

			Item { implicitWidth: 1; implicitHeight: 1 }
			ConfigCheckBox {
				configKey: 'clockLineBold1'
				text: i18n("Bold")
			}

			// Line 2
			Item { implicitWidth: 1; implicitHeight: 1 }
			ConfigCheckBox {
				Layout.topMargin: Kirigami.Units.largeSpacing
				configKey: 'clockShowLine2'
				text: i18n("Show a second line")
			}

			RowLabel {
				text: i18n("Line 2:")
				enabled: page.cfgGet('clockShowLine2')
			}
			RowLayout {
				Layout.fillWidth: true
				enabled: page.cfgGet('clockShowLine2')
				ConfigString {
					id: clockTimeFormat2
					configKey: 'clockTimeFormat2'
					placeholderText: localeDateFormat
				}
				QQC2.Label {
					text: Qt.formatDateTime(new Date(), line2TimeFormat)
					opacity: 0.8
				}
			}

			RowLabel {
				text: i18n("Presets:")
				enabled: page.cfgGet('clockShowLine2')
			}
			Flow {
				Layout.fillWidth: true
				enabled: page.cfgGet('clockShowLine2')
				spacing: Kirigami.Units.smallSpacing
				QQC2.Button {
					property string dateFormat: {
						// org.kde.plasma.digitalclock
						// remove "dddd" from the locale format string
						// /all/ locales in LongFormat have "dddd" either
						// at the beginning or at the end. so we just
						// remove it + the delimiter and space
						var format = Qt.locale().dateFormat(Locale.LongFormat)
						format = format.replace(/(^dddd.?\s)|(,?\sdddd$)/, "")
						return format
					}
					text: Qt.formatDate(new Date(), dateFormat)
					onClicked: clockTimeFormat2.value = dateFormat
				}
				QQC2.Button {
					property string dateFormat: Qt.locale().dateFormat(Locale.ShortFormat)
					text: Qt.formatDate(new Date(), dateFormat)
					onClicked: clockTimeFormat2.value = dateFormat
				}
				QQC2.Button {
					property string dateFormat: 'MMM d'
					text: Qt.formatDateTime(new Date(), dateFormat)
					onClicked: clockTimeFormat2.value = dateFormat
				}
			}

			Item { implicitWidth: 1; implicitHeight: 1 }
			ConfigCheckBox {
				enabled: page.cfgGet('clockShowLine2')
				configKey: 'clockLineBold2'
				text: i18n("Bold")
			}
		}

		QQC2.ToolButton {
			id: sizeToggle
			checkable: true
			icon.name: checked ? "arrow-down" : "arrow-right"
			text: i18n("Size")
		}
		ConfigSection {
			visible: sizeToggle.checked

			RowLayout {
				QQC2.Label {
					text: i18n("Fixed clock height:")
				}
				ConfigSpinBox {
					configKey: 'clockMaxHeight'
					suffix: i18n("px")
					minimumValue: 0
				}
				QQC2.Label {
					text: i18n("(0px = scale to fit)")
				}
			}

			ConfigSlider {
				configKey: 'clockLine2HeightRatio'
				before: i18n("Line 2 height:")
				after: Math.floor(value * 100) + '%'
				minimumValue: 0.3
				maximumValue: 0.7
				stepSize: 0.01
			}
		}

		HeaderText {
			text: i18n("Scrolling over the clock")
			level: 3
		}
		ConfigSection {
			QQC2.ButtonGroup { id: clockMousewheelGroup }

			QQC2.RadioButton {
				text: i18n("Does nothing")
				QQC2.ButtonGroup.group: clockMousewheelGroup
				checked: page.wheelMode === 'none'
				onClicked: page.cfgSet('clockMouseWheel', 'None')
			}

			QQC2.RadioButton {
				text: i18n("Changes the volume (with Plasma's on-screen display)")
				QQC2.ButtonGroup.group: clockMousewheelGroup
				checked: page.wheelMode === 'volume'
				onClicked: {
					page.cfgSet('clockMouseWheel', 'RunCommands')
					page.cfgSet('clockMouseWheelUp', page.volumeUpCommand)
					page.cfgSet('clockMouseWheelDown', page.volumeDownCommand)
				}
			}

			QQC2.RadioButton {
				id: customWheelRadio
				text: i18n("Runs a command of your own")
				QQC2.ButtonGroup.group: clockMousewheelGroup
				checked: page.wheelMode === 'custom'
				onClicked: page.cfgSet('clockMouseWheel', 'RunCommands')
			}
			RowLayout {
				Layout.fillWidth: true
				enabled: customWheelRadio.checked
				Text { width: indentWidth } // indent
				QQC2.Label {
					text: i18n("Scroll up:")
				}
				ConfigString {
					id: clockMouseWheelUp
					configKey: 'clockMouseWheelUp'
				}
			}
			RowLayout {
				Layout.fillWidth: true
				enabled: customWheelRadio.checked
				Text { width: indentWidth } // indent
				QQC2.Label {
					text: i18n("Scroll down:")
				}
				ConfigString {
					id: clockMouseWheelDown
					configKey: 'clockMouseWheelDown'
				}
			}
		}

	}

	HeaderText {
		text: i18n("Troubleshooting")
	}
	ConfigSection {
		QQC2.Label {
			Layout.fillWidth: true
			wrapMode: Text.Wrap
			text: i18n("Debug logging can record sensitive information, such as calendar details. Read it with %1.", "<b>journalctl --user -u plasma-plasmashell</b>")
			textFormat: Text.StyledText
		}
		ConfigCheckBox {
			configKey: 'debugging'
			text: i18n("Log debugging details")
		}
	}
}
