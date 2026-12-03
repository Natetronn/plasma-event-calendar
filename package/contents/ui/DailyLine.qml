import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.plasmoid

import "Shared.js" as Shared
import "./weather/WeatherApi.js" as WeatherApi
import "./weather/WeatherFormat.js" as WeatherFormat

// One line of daily highs and lows: the day, a small icon and "high low", for today and the days
// after it. Sits under the hourly strip in Today First.
RowLayout {
	id: dailyLine
	spacing: Kirigami.Units.smallSpacing

	property int maxDays: 5
	readonly property var days: {
		var list = (logic.dailyWeatherData && logic.dailyWeatherData.list) || []
		var today = new Date(timeModel.currentTime)
		today.setHours(0, 0, 0, 0)
		var out = []
		for (var i = 0; i < list.length && out.length < maxDays; i++) {
			var d = new Date(list[i].dt * 1000)
			if (new Date(d.getFullYear(), d.getMonth(), d.getDate()) < today) {
				continue
			}
			out.push(list[i])
		}
		return out
	}

	visible: WeatherApi.weatherIsSetup(Plasmoid.configuration) && days.length > 0

	Repeater {
		model: dailyLine.days

		delegate: Item {
			id: cell
			Layout.fillWidth: true
			Layout.preferredWidth: 1 // equal widths
			implicitHeight: cellRow.implicitHeight

			readonly property var item: modelData
			readonly property date day: new Date(item.dt * 1000)
			readonly property bool isToday: Shared.isSameDate(day, timeModel.currentTime)

			HoverHandler {
				id: hover
			}
			PlasmaComponents3.ToolTip {
				visible: hover.hovered && text !== ''
				delay: Kirigami.Units.toolTipDelay
				text: {
					var lines = []
					if (cell.item.description) {
						lines.push(cell.item.description.charAt(0).toUpperCase() + cell.item.description.slice(1))
					}
					var wind = WeatherFormat.windText(cell.item, Plasmoid.configuration.weatherUnits)
					if (wind) {
						lines.push(i18nc("label before the wind speed and direction", "Wind: %1", wind))
					}
					return lines.join('\n')
				}
			}

			RowLayout {
				id: cellRow
				anchors.centerIn: parent
				spacing: Kirigami.Units.smallSpacing

				PlasmaComponents3.Label {
					text: cell.isToday ? i18n("Today") : Qt.formatDate(cell.day, "ddd")
					font: Kirigami.Theme.smallFont
					color: cell.isToday ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
					opacity: cell.isToday ? 1 : 0.7
				}
				FontIcon {
					source: cell.item.iconName || ''
					color: Kirigami.Theme.textColor
					showOutline: Plasmoid.configuration.showOutlines
					height: Kirigami.Units.iconSizes.small
					Layout.preferredHeight: height
					Layout.preferredWidth: height * 1.6
				}
				PlasmaComponents3.Label {
					textFormat: Text.StyledText
					text: {
						var t = cell.item.temp || {}
						var hi = isNaN(t.max) ? '?' : Math.ceil(t.max) + '°'
						var lo = isNaN(t.min) ? '?' : Math.floor(t.min) + '°'
						return '<b>' + hi + '</b> <font color="' + Kirigami.Theme.disabledTextColor + '">' + lo + '</font>'
					}
				}
			}
		}
	}
}
