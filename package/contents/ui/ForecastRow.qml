import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.plasmoid

import "Shared.js" as Shared
import "./weather/WeatherApi.js" as WeatherApi
import "./weather/WeatherFormat.js" as WeatherFormat

// A row of daily forecast tiles (day, icon, high/low), used by the redesigned popups.
// Clicking a tile opens the city's forecast in the browser.
RowLayout {
	id: forecastRow
	spacing: Kirigami.Units.smallSpacing

	property int maxDays: 5
	readonly property bool isSetup: WeatherApi.weatherIsSetup(Plasmoid.configuration)
	readonly property var days: {
		var list = (logic.dailyWeatherData && logic.dailyWeatherData.list) || []
		var today = new Date(timeModel.currentTime)
		today.setHours(0, 0, 0, 0)
		var out = []
		for (var i = 0; i < list.length && out.length < maxDays; i++) {
			var d = new Date(list[i].dt * 1000)
			var day = new Date(d.getFullYear(), d.getMonth(), d.getDate())
			if (day < today) {
				continue
			}
			out.push(list[i])
		}
		return out
	}

	visible: isSetup && days.length > 0

	Repeater {
		model: forecastRow.days

		delegate: LinkRect {
			id: tile
			Layout.fillWidth: true
			Layout.preferredWidth: 1 // equal widths
			implicitWidth: tileColumn.implicitWidth + Kirigami.Units.smallSpacing * 2
			implicitHeight: tileColumn.implicitHeight + Kirigami.Units.smallSpacing * 2

			readonly property var item: modelData
			readonly property date day: new Date(item.dt * 1000)
			readonly property bool isToday: Shared.isSameDate(day, timeModel.currentTime)

			tooltipMainText: item.description || ''
			// Morning / day / evening / night temperatures, when the provider has them.
			tooltipSubText: {
				var lines = []
				var t = item.temp
				if (t && typeof t.morn !== 'undefined') {
					lines.push(i18n("<b>Morning:</b> %1°", Math.round(t.morn)))
					lines.push(i18n("<b>Day:</b> %1°", Math.round(t.day)))
					lines.push(i18n("<b>Evening:</b> %1°", Math.round(t.eve)))
					lines.push(i18n("<b>Night:</b> %1°", Math.round(t.night)))
				}
				var wind = WeatherFormat.windText(item, Plasmoid.configuration.weatherUnits)
				if (wind) {
					lines.push(i18n("<b>Wind:</b> %1", wind))
				}
				return lines.join('<br>')
			}
			onLeftClicked: WeatherApi.openCityUrl(Plasmoid.configuration)

			radius: Kirigami.Units.cornerRadius
			backgroundColor: Qt.alpha(Kirigami.Theme.textColor, 0.05)
			backgroundHoverColor: Qt.alpha(Kirigami.Theme.textColor, 0.10)

			ColumnLayout {
				id: tileColumn
				anchors.centerIn: parent
				spacing: 0

				PlasmaComponents3.Label {
					Layout.alignment: Qt.AlignHCenter
					text: tile.isToday ? i18n("Today") : Qt.formatDate(tile.day, "ddd")
					font: Kirigami.Theme.smallFont
					color: tile.isToday ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
					opacity: tile.isToday ? 1 : 0.7
				}

				FontIcon {
					Layout.alignment: Qt.AlignHCenter
					// Some weather glyphs (showers, sun behind clouds) draw above their box, so
					// leave a little room under the day name.
					Layout.topMargin: Math.round(Kirigami.Units.smallSpacing * 1.5)
					source: tile.item.iconName || ''
					color: Kirigami.Theme.textColor
					showOutline: Plasmoid.configuration.showOutlines
					// The board's tiles use a ~24 px icon.
					height: Math.round(Kirigami.Units.iconSizes.smallMedium * 1.1)
					Layout.preferredHeight: height
					Layout.preferredWidth: height * 1.4
				}

				PlasmaComponents3.Label {
					Layout.alignment: Qt.AlignHCenter
					textFormat: Text.StyledText
					text: {
						var t = tile.item.temp || {}
						var hi = isNaN(t.max) ? '?' : Math.ceil(t.max) + '°'
						var lo = isNaN(t.min) ? '?' : Math.floor(t.min) + '°'
						return '<b>' + hi + '</b> <font color="' + Kirigami.Theme.disabledTextColor + '">' + lo + '</font>'
					}
				}
			}
		}
	}
}
