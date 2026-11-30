import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.plasma.extras as PlasmaExtras

import ".."
import "../lib"

ConfigPage {
	id: page

	HeaderText {
		text: i18n("Data")
	}

	ConfigComboBox {
		id: weatherService
		configKey: 'weatherService'

		model: [
			{ value: 'OpenWeatherMap', text: 'OpenWeatherMap' },
			{ value: 'WeatherCanada', text: 'WeatherCanada' },
		]
	}

	ConfigSection {
		RowLayout {
			visible: plasmoid.configuration.debugging && weatherService.value === 'OpenWeatherMap'
			QQC2.Label {
				text: i18n("API App Id:")
			}
			ConfigString {
				configKey: 'openWeatherMapAppId'
			}
		}

		RowLayout {
			visible: weatherService.value === 'OpenWeatherMap'
			QQC2.Label {
				text: i18n("City Id:")
			}
			ConfigString {
				id: weatherCityId
				configKey: 'openWeatherMapCityId'
				placeholderText: i18n("Eg: 5983720")
			}
			QQC2.Button {
				text: i18n("Find City")
				onClicked: openWeatherMapCityDialog.open()
			}

			OpenWeatherMapCityDialog {
				id: openWeatherMapCityDialog
				onAccepted: {
					weatherCityId.value = selectedCityId
				}
			}
		}

		RowLayout {
			visible: weatherService.value === 'WeatherCanada'
			QQC2.Label {
				text: i18n("City Id:")
			}
			ConfigString {
				id: weatherCanadaCityId
				configKey: 'weatherCanadaCityId'
				placeholderText: i18n("Eg: on-14")
			}
			QQC2.Button {
				text: i18n("Find City")
				onClicked: weatherCanadaCityDialog.open()
			}

			WeatherCanadaCityDialog {
				id: weatherCanadaCityDialog
				onAccepted: {
					weatherCanadaCityId.value = selectedCityId
				}
			}
		}
	}

	HeaderText {
		text: i18n("Settings")
	}

	ConfigSection {
		ConfigSpinBox {
			// configKey: 'weatherPollInterval'
			before: i18n("Update forecast every: ")
			enabled: false
			value: 60
			suffix: i18nc("Polling interval in minutes", "min")
			minimumValue: 60
			maximumValue: 90
		}
	}

	HeaderText {
		text: i18n("Style")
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
