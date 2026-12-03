import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid

import ".."
import "../lib"

// Which popup layout to use, and what it shows.
ConfigPage {
	id: page

	property int indentWidth: Kirigami.Units.gridUnit

	HeaderText {
		text: i18n("Popup layout")
	}

	// One card per layout, with a picture of it: click a card to switch (the popup changes straight away).
	Flow {
		id: layoutCards
		Layout.fillWidth: true
		Layout.preferredHeight: childrenRect.height // a Flow in a layout doesn't report its wrapped height
		spacing: Kirigami.Units.largeSpacing

		readonly property var layouts: [
			{ value: 'standard', image: 'standard', name: i18n("Plasma Native"), text: i18n("The month and a 5-day forecast beside the agenda") },
			{ value: 'today', image: 'today', name: i18n("Today First"), text: i18n("Today's date and weather, the next hours, then the month and agenda") },
			{ value: 'compact', image: 'compact', name: i18n("Compact"), text: i18n("One narrow column with Agenda, Month and Clock tabs") },
		]

		Repeater {
			model: layoutCards.layouts

			delegate: QQC2.AbstractButton {
				id: card
				width: Kirigami.Units.gridUnit * 14
				checkable: true
				autoExclusive: true
				checked: Plasmoid.configuration.popupLayout === modelData.value
				onClicked: {
					checked = true
					Plasmoid.configuration.popupLayout = modelData.value
				}
				padding: Kirigami.Units.largeSpacing

				background: Rectangle {
					radius: Kirigami.Units.cornerRadius
					color: card.hovered ? Qt.alpha(Kirigami.Theme.textColor, 0.08) : Qt.alpha(Kirigami.Theme.textColor, 0.04)
					border.width: card.checked ? 2 : 1
					border.color: card.checked ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.2)
				}

				contentItem: ColumnLayout {
					spacing: Kirigami.Units.smallSpacing

					Image {
						Layout.alignment: Qt.AlignHCenter
						Layout.preferredHeight: Kirigami.Units.gridUnit * 9
						Layout.preferredWidth: Kirigami.Units.gridUnit * 12.5
						source: Qt.resolvedUrl("../../images/layouts/" + modelData.image + ".png")
						fillMode: Image.PreserveAspectFit
						smooth: true
					}
					RowLayout {
						Layout.fillWidth: true
						Kirigami.Icon {
							source: "checkmark"
							visible: card.checked
							color: Kirigami.Theme.highlightColor
							Layout.preferredWidth: Kirigami.Units.iconSizes.small
							Layout.preferredHeight: Kirigami.Units.iconSizes.small
						}
						QQC2.Label {
							Layout.fillWidth: true
							text: modelData.name
							font.bold: true
						}
					}
					QQC2.Label {
						Layout.fillWidth: true
						text: modelData.text
						wrapMode: Text.Wrap
						opacity: 0.7
						font: Kirigami.Theme.smallFont
					}
				}
			}
		}
	}

	QQC2.Label {
		Layout.fillWidth: true
		wrapMode: Text.Wrap
		opacity: 0.7
		font: Kirigami.Theme.smallFont
		text: i18n("Plasma remembers the popup's size. If a layout opens at an awkward size, drag its edge once to resize it.")
	}

	HeaderText {
		text: i18n("Show in the popup")
	}

	ConfigSection {
		ConfigCheckBox {
			configKey: 'widgetShowMeteogram'
			text: i18n("Weather forecast")
		}

		ConfigCheckBox {
			id: widgetShowTimer
			configKey: 'widgetShowTimer'
			text: i18n("Timer")
		}
		RowLayout {
			Item { implicitWidth: page.indentWidth }
			ConfigSound {
				label: i18n("Timer sound:")
				sfxEnabledKey: 'timerSfxEnabled'
				sfxPathKey: 'timerSfxFilepath'
				sfxPathDefaultValue: '/usr/share/sounds/freedesktop/stereo/complete.oga'
				enabled: widgetShowTimer.checked
			}
		}
	}

	HeaderText {
		text: i18n("Focus (Pomodoro)")
	}

	QQC2.Label {
		Layout.fillWidth: true
		wrapMode: Text.Wrap
		opacity: 0.7
		font: Kirigami.Theme.smallFont
		text: i18n("The Focus page on the Compact layout's Clock tab runs focus sessions with short breaks, and a long break every few sessions. It uses the timer sound.")
	}

	ConfigSection {
		ConfigSpinBox {
			configKey: 'pomodoroFocusMinutes'
			before: i18n("Focus session:")
			suffix: i18nc("minutes", "min")
			minimumValue: 1
			maximumValue: 180
		}
		ConfigSpinBox {
			configKey: 'pomodoroShortBreakMinutes'
			before: i18n("Short break:")
			suffix: i18nc("minutes", "min")
			minimumValue: 1
			maximumValue: 60
		}
		ConfigSpinBox {
			configKey: 'pomodoroLongBreakMinutes'
			before: i18n("Long break:")
			suffix: i18nc("minutes", "min")
			minimumValue: 1
			maximumValue: 120
		}
		ConfigSpinBox {
			configKey: 'pomodoroSessionsBeforeLongBreak'
			before: i18n("Long break after every:")
			after: i18n("focus sessions")
			minimumValue: 1
			maximumValue: 12
		}
		ConfigCheckBox {
			configKey: 'pomodoroAutoStart'
			text: i18n("Start the next phase by itself")
		}
	}

	HeaderText {
		text: i18n("Alarms")
	}

	QQC2.Label {
		Layout.fillWidth: true
		wrapMode: Text.Wrap
		opacity: 0.7
		font: Kirigami.Theme.smallFont
		text: i18n("Alarms and extra timers are on the Clock tab of the Compact layout. They ring while the popup is closed.")
	}

	ConfigSection {
		ConfigSound {
			label: i18n("Alarm sound:")
			sfxEnabledKey: 'alarmSfxEnabled'
			sfxPathKey: 'alarmSfxPath'
			sfxPathDefaultValue: '/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga'
		}
	}

	HeaderText {
		text: i18n("Desktop widget")
	}

	ConfigSection {
		ConfigCheckBox {
			configKey: 'showBackground'
			text: i18n("Show a background when placed on the desktop")
		}
	}
}
