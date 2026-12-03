import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid

import ".."
import "../lib"

ConfigPage {
	id: page

	HeaderText {
		text: i18n("Weather provider")
	}

	ConfigComboBox {
		id: weatherService
		configKey: 'weatherService'

		model: [
			{ value: 'OpenWeatherMap', text: i18n("OpenWeatherMap: worldwide, needs a free API key") },
			{ value: 'WeatherCanada', text: i18n("Environment Canada: Canadian cities, no key needed") },
		]
	}

	// OpenWeatherMap: each user brings their own free key (none is bundled).
	ColumnLayout {
		visible: weatherService.value === 'OpenWeatherMap'
		Layout.fillWidth: true
		spacing: Kirigami.Units.smallSpacing

		QQC2.ToolButton {
			id: owmStepsToggle
			checkable: true
			checked: !page.cfgGet('openWeatherMapAppId')
			icon.name: checked ? "arrow-down" : "arrow-right"
			text: i18n("How to get a free API key (about 2 minutes)")
		}

		ColumnLayout {
			visible: owmStepsToggle.checked
			Layout.fillWidth: true
			Layout.leftMargin: Kirigami.Units.gridUnit
			spacing: Kirigami.Units.smallSpacing

			LinkText {
				Layout.fillWidth: true
				wrapMode: Text.Wrap
				text: i18n("1. Create a free account at <a href=\"%1\">openweathermap.org</a>.", "https://home.openweathermap.org/users/sign_up")
			}
			LinkText {
				Layout.fillWidth: true
				wrapMode: Text.Wrap
				text: i18n("2. Open your <a href=\"%1\">API keys</a> page and copy the key (the free plan is enough).", "https://home.openweathermap.org/api_keys")
			}
			QQC2.Label {
				Layout.fillWidth: true
				wrapMode: Text.Wrap
				text: i18n("3. Paste it below, then find your city. A brand new key can take an hour or two before it starts working.")
			}
		}

		RowLayout {
			QQC2.Label {
				id: owmKeyLabel
				text: i18n("API key:")
				Layout.preferredWidth: Math.max(implicitWidth, owmCityLabel.implicitWidth)
				horizontalAlignment: Text.AlignRight
			}
			ConfigString {
				configKey: 'openWeatherMapAppId'
				placeholderText: i18n("Paste your OpenWeatherMap API key")
				Layout.fillWidth: true
			}
		}

		RowLayout {
			QQC2.Label {
				id: owmCityLabel
				text: i18n("City:")
				Layout.preferredWidth: Math.max(implicitWidth, owmKeyLabel.implicitWidth)
				horizontalAlignment: Text.AlignRight
			}
			ConfigString {
				id: weatherCityId
				configKey: 'openWeatherMapCityId'
				placeholderText: i18n("City id, eg: 5983720")
				Layout.fillWidth: true
			}
			QQC2.Button {
				text: i18n("Find City…")
				enabled: !!page.cfgGet('openWeatherMapAppId')
				onClicked: {
					page.cfgFlush() // the city search reads the saved API key
					openWeatherMapCityDialog.open()
				}
				QQC2.ToolTip.text: i18n("Enter your API key first: the city search uses it.")
				QQC2.ToolTip.visible: hovered && !enabled
			}

			OpenWeatherMapCityDialog {
				id: openWeatherMapCityDialog
				onAccepted: {
					weatherCityId.value = selectedCityId
				}
			}
		}
	}

	RowLayout {
		visible: weatherService.value === 'WeatherCanada'
		QQC2.Label {
			text: i18n("City:")
		}
		ConfigString {
			id: weatherCanadaCityId
			configKey: 'weatherCanadaCityId'
			placeholderText: i18n("City id, eg: on-14")
			Layout.fillWidth: true
		}
		QQC2.Button {
			text: i18n("Find City…")
			onClicked: weatherCanadaCityDialog.open()
		}

		WeatherCanadaCityDialog {
			id: weatherCanadaCityDialog
			onAccepted: {
				weatherCanadaCityId.value = selectedCityId
			}
		}
	}

	HeaderText {
		text: i18n("Display")
	}

	ConfigSection {
		ConfigRadioButtonGroup {
			configKey: 'weatherUnits'
			label: i18n("Units:")
			model: [
				{ value: 'metric', text: i18n("Celsius") },
				{ value: 'imperial', text: i18n("Fahrenheit") },
				{ value: 'kelvin', text: i18n("Kelvin") },
			]
		}
	}

	ConfigSection {
		ConfigCheckBox {
			configKey: 'showOutlines'
			text: i18n("Outline weather icons (easier to see on busy wallpapers)")
		}
	}
}
