import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.plasmoid

import "LocaleFuncs.js" as LocaleFuncs
import "./weather/WeatherFormat.js" as WeatherFormat
import "./weather/WeatherApi.js" as WeatherApi

// Layout A's hourly forecast strip, drawn from its design board: a rounded card with one column
// per forecast step (12 at most): the time, an icon, the temperature, and a rain bar with the
// amount when rain is expected. Hovering a column adds the wind.
Rectangle {
	id: strip

	property int maxColumns: 12
	readonly property var hours: ((logic.hourlyWeatherData && logic.hourlyWeatherData.list) || []).slice(0, maxColumns)
	// Environment Canada gives a chance in percent, OpenWeatherMap a depth in mm.
	readonly property string rainUnits: WeatherApi.getRainUnits(Plasmoid.configuration)
	readonly property real maxRain: rainUnits === '%' ? 100 : 2 // what fills the bar
	readonly property string units: Plasmoid.configuration.weatherUnits

	visible: WeatherApi.weatherIsSetup(Plasmoid.configuration) && hours.length > 0
	radius: Kirigami.Units.cornerRadius * 2
	color: Qt.alpha(Kirigami.Theme.textColor, 0.05)
	implicitHeight: columns.implicitHeight + Kirigami.Units.largeSpacing * 2

	function hourLabel(index) {
		if (index === 0) {
			return i18nc("the current hour in the forecast", "Now")
		}
		var d = new Date(hours[index].dt * 1000)
		if (appletConfig.clock24h) {
			return Qt.formatTime(d, "HH")
		}
		// 12-hour clock: bare numbers, with AM/PM where it changes from the previous column.
		var prev = new Date(hours[index - 1].dt * 1000)
		var h = d.getHours() % 12 === 0 ? 12 : d.getHours() % 12
		if ((prev.getHours() < 12) !== (d.getHours() < 12)) {
			return h + " " + (d.getHours() < 12 ? Qt.locale().amText : Qt.locale().pmText)
		}
		return "" + h
	}

	RowLayout {
		id: columns
		anchors.left: parent.left
		anchors.right: parent.right
		anchors.verticalCenter: parent.verticalCenter
		anchors.leftMargin: Kirigami.Units.smallSpacing
		anchors.rightMargin: Kirigami.Units.smallSpacing
		spacing: 0

		Repeater {
			model: strip.hours

			ColumnLayout {
				Layout.fillWidth: true
				Layout.preferredWidth: 1
				spacing: Math.round(Kirigami.Units.smallSpacing / 2)

				readonly property real rain: modelData.precipitation || 0

				HoverHandler {
					id: hover
				}
				PlasmaComponents3.ToolTip {
					visible: hover.hovered && text !== ''
					delay: Kirigami.Units.toolTipDelay
					text: {
						var lines = []
						if (modelData.description) {
							lines.push(modelData.description.charAt(0).toUpperCase() + modelData.description.slice(1))
						}
						var wind = WeatherFormat.windText(modelData, strip.units)
						if (wind) {
							lines.push(i18nc("label before the wind speed and direction", "Wind: %1", wind))
						}
						if (rain > 0) {
							lines.push(i18nc("label before the rain amount", "Rain: %1", WeatherFormat.rainText(rain, strip.units, strip.rainUnits)))
						}
						return lines.join('\n')
					}
				}

				PlasmaComponents3.Label {
					Layout.alignment: Qt.AlignHCenter
					text: strip.hourLabel(index)
					font.pixelSize: Math.round(Kirigami.Theme.smallFont.pixelSize * 0.95)
					opacity: 0.65
				}
				FontIcon {
					Layout.alignment: Qt.AlignHCenter
					source: modelData.iconName || ''
					color: Kirigami.Theme.textColor
					showOutline: Plasmoid.configuration.showOutlines
					height: Kirigami.Units.iconSizes.smallMedium
					Layout.preferredHeight: height
					Layout.preferredWidth: height * 1.3
				}
				PlasmaComponents3.Label {
					Layout.alignment: Qt.AlignHCenter
					text: typeof modelData.temp === 'number' ? Math.round(modelData.temp) + '°' : ''
					font.weight: Font.DemiBold
				}
				// Rain bar, bottom-aligned in a fixed-height slot.
				Item {
					Layout.alignment: Qt.AlignHCenter
					implicitWidth: Math.round(Kirigami.Units.gridUnit * 1.0)
					implicitHeight: Math.round(Kirigami.Units.gridUnit * 0.8)
					Rectangle {
						anchors.bottom: parent.bottom
						width: parent.width
						height: rain > 0 ? Math.max(2, Math.round(parent.height * Math.min(rain / strip.maxRain, 1))) : 0
						radius: 2
						color: Qt.alpha(Kirigami.Theme.highlightColor, 0.75)
					}
				}
				PlasmaComponents3.Label {
					Layout.alignment: Qt.AlignHCenter
					text: rain > 0 ? WeatherFormat.rainText(rain, strip.units, strip.rainUnits) : " "
					font.pixelSize: Math.round(Kirigami.Theme.smallFont.pixelSize * 0.85)
					opacity: 0.6
				}
			}
		}
	}
}
