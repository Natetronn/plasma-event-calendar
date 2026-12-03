import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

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

	property bool showDebug: plasmoid.configuration.debugging
	property int indentWidth: 24 * Kirigami.Units.devicePixelRatio

	// Plasma's own volume shortcuts, which show its on-screen display. (dbus-send ships with
	// D-Bus everywhere; "qdbus" is "qdbus6" on many Plasma 6 systems.)
	readonly property string volumeUpCommand: 'dbus-send --session --dest=org.kde.kglobalaccel /component/kmix org.kde.kglobalaccel.Component.invokeShortcut string:increase_volume'
	readonly property string volumeDownCommand: 'dbus-send --session --dest=org.kde.kglobalaccel /component/kmix org.kde.kglobalaccel.Component.invokeShortcut string:decrease_volume'
	// 'none' | 'volume' | 'custom', worked out from what's saved.
	readonly property string wheelMode: {
		if (plasmoid.configuration.clockMouseWheel !== 'RunCommands') {
			return 'none'
		}
		if (plasmoid.configuration.clockMouseWheelUp === volumeUpCommand && plasmoid.configuration.clockMouseWheelDown === volumeDownCommand) {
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
	ColumnLayout {
		HeaderText {
			text: i18n("Time Format")
			level: 3
		}

		LinkText {
			text: '<a href="https://doc.qt.io/qt-6/qml-qtqml-qt.html#formatDateTime-method">' + i18n("Time Format Documentation") + '</a>'
		}

		ConfigSection {
			ConfigFontFamily {
				id: clockFontFamily
				configKey: 'clockFontFamily'
				before: i18n("Font:")
			}

		}

		ConfigSection {
			RowLayout {
				Layout.fillWidth: true
				QQC2.Label {
					text: i18n("Line 1:")
				}
				ConfigString {
					id: clockTimeFormat
					configKey: 'clockTimeFormat1'
					placeholderText: localeTimeFormat
				}
				QQC2.Label {
					text: Qt.formatDateTime(new Date(), line1TimeFormat)
				}
			}

			RowLayout {
				Layout.fillWidth: true
				Text { width: indentWidth } // indent
				QQC2.Label {
					text: i18n("Preset:")
				}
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

			RowLayout {
				Layout.fillWidth: true
				Text { width: indentWidth } // indent
				ConfigCheckBox {
					configKey: 'clockLineBold1'
					text: i18n("Bold")
				}
			}
		}

		ConfigSection {
			RowLayout {
				Layout.fillWidth: true
				ConfigCheckBox {
					configKey: 'clockShowLine2'
					text: i18n("Line 2:")
				}
				ConfigString {
					id: clockTimeFormat2
					configKey: 'clockTimeFormat2'
					placeholderText: localeDateFormat
				}
				QQC2.Label {
					text: Qt.formatDateTime(new Date(), line2TimeFormat)
				}
			}

			RowLayout {
				Layout.fillWidth: true
				Text { width: indentWidth } // indent
				QQC2.Label {
					text: i18n("Preset:")
				}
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

			RowLayout {
				Layout.fillWidth: true
				Text { width: indentWidth } // indent
				ConfigCheckBox {
					configKey: 'clockLineBold2'
					text: i18n("Bold")
				}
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
				onClicked: plasmoid.configuration.clockMouseWheel = 'None'
			}

			QQC2.RadioButton {
				text: i18n("Changes the volume (with Plasma's on-screen display)")
				QQC2.ButtonGroup.group: clockMousewheelGroup
				checked: page.wheelMode === 'volume'
				onClicked: {
					plasmoid.configuration.clockMouseWheel = 'RunCommands'
					plasmoid.configuration.clockMouseWheelUp = page.volumeUpCommand
					plasmoid.configuration.clockMouseWheelDown = page.volumeDownCommand
				}
			}

			QQC2.RadioButton {
				id: customWheelRadio
				text: i18n("Runs a command of your own")
				QQC2.ButtonGroup.group: clockMousewheelGroup
				checked: page.wheelMode === 'custom'
				onClicked: plasmoid.configuration.clockMouseWheel = 'RunCommands'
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
