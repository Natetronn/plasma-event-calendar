import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.plasmoid

import "./weather/WeatherApi.js" as WeatherApi

// Why there's no weather, where the layouts would show it: not set up yet, or the last fetch
// failed (eg. OpenWeatherMap refused the key). Hidden when the weather is fine or turned off.
PlasmaComponents3.Label {
	id: status

	readonly property bool isSetup: WeatherApi.weatherIsSetup(Plasmoid.configuration)
	readonly property string message: {
		if (!Plasmoid.configuration.widgetShowMeteogram) {
			return ''
		}
		if (!isSetup) {
			return i18n("Set up the weather (a free API key and your city) on the Weather settings page to see the forecast here.")
		}
		var err = logic.lastForecastErr
		if (!err) {
			return ''
		}
		err = '' + err
		if (err.indexOf('401') >= 0) {
			return i18n("OpenWeatherMap didn't accept the API key. New keys can take an hour or two to start working; otherwise check the key on the Weather settings page.")
		}
		return i18n("Couldn't load the weather: %1", err.split('\n')[0])
	}

	visible: message !== ''
	text: message
	wrapMode: Text.Wrap
	opacity: 0.65
	font: Kirigami.Theme.smallFont
}
