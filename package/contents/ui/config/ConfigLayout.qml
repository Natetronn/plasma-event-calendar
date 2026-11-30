import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

import ".."
import "../lib"

// Which popup layout to use, and what it shows.
ConfigPage {
	id: page

	property int indentWidth: Kirigami.Units.gridUnit

	HeaderText {
		text: i18n("Popup layout")
	}

	ConfigRadioButtonGroup {
		configKey: 'popupLayout'
		model: [
			{ value: 'standard', text: i18n("Plasma-native: the month and a 5-day forecast beside the agenda") },
			{ value: 'today', text: i18n("Today first: today's date and weather, the next hours, then the month and agenda") },
			{ value: 'compact', text: i18n("Compact: one narrow column with Agenda, Month and Timer tabs") },
		]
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
				label: i18n("Sound:")
				sfxEnabledKey: 'timerSfxEnabled'
				sfxPathKey: 'timerSfxFilepath'
				sfxPathDefaultValue: '/usr/share/sounds/freedesktop/stereo/complete.oga'
				enabled: widgetShowTimer.checked
			}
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
