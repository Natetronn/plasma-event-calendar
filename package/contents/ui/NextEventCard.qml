import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.plasmoid

import "LocaleFuncs.js" as LocaleFuncs
import "Shared.js" as Shared
import "./weather/WeatherApi.js" as WeatherApi
import "./weather/WeatherFormat.js" as WeatherFormat

// Layout C's "Up next" card, drawn from its design board: a countdown pill and the time range,
// the next event's title, then today's weather (now, how long the rain lasts, high and low) with
// a small temperature trend for the next 12 hours. Call refresh() when events change.
Rectangle {
	id: card

	radius: Kirigami.Units.cornerRadius * 3
	color: Qt.alpha(Kirigami.Theme.textColor, 0.06)
	implicitHeight: cardColumn.implicitHeight + Kirigami.Units.largeSpacing * 3

	property var nextEvent: null
	property string badgeText: ""
	property string whenText: ""

	function refresh() {
		var now = new Date(timeModel.currentTime)
		var best = Shared.findNextEvent(eventModel.eventsData && eventModel.eventsData.items, now, 7)
		nextEvent = best
		if (!best) {
			badgeText = ""
			whenText = ""
			return
		}
		var args = { clock24h: appletConfig.clock24h }
		whenText = LocaleFuncs.formatEventTime(best.startDateTime, args) + " – " + LocaleFuncs.formatEventTime(best.endDateTime, args)
		var minutes = Math.round((best.startDateTime - now) / 60000)
		if (best.startDateTime <= now) {
			badgeText = i18nc("event is happening now", "Now")
		} else if (Shared.isSameDate(best.startDateTime, now)) {
			badgeText = minutes < 60
				? i18nc("event starts in %1 minutes", "In %1 min", Math.max(1, minutes))
				: i18nc("event starts in %1 hours", "In %1 h", Math.round(minutes / 60))
		} else {
			var tomorrow = new Date(now)
			tomorrow.setDate(tomorrow.getDate() + 1)
			badgeText = Shared.isSameDate(best.startDateTime, tomorrow) ? i18n("Tomorrow") : Qt.locale().dayName(best.startDateTime.getDay(), Locale.LongFormat)
		}
	}

	Connections {
		target: timeModel
		function onMinuteChanged() { card.refresh() }
		function onLoaded() { card.refresh() }
	}
	Component.onCompleted: refresh()

	//--- Weather
	readonly property var todayForecast: {
		var list = (logic.dailyWeatherData && logic.dailyWeatherData.list) || []
		for (var i = 0; i < list.length; i++) {
			if (Shared.isSameDate(new Date(list[i].dt * 1000), timeModel.currentTime)) {
				return list[i]
			}
		}
		return null
	}
	readonly property var hourly: ((logic.hourlyWeatherData && logic.hourlyWeatherData.list) || []).slice(0, 12)
	readonly property var weatherNow: logic.currentWeatherData
	readonly property bool showWeather: WeatherApi.weatherIsSetup(Plasmoid.configuration) && Plasmoid.configuration.widgetShowMeteogram && (!!weatherNow || !!todayForecast)

	function isWet(item) {
		return !!item && !!item.iconName && /rain|shower|storm|snow|sleet|drizzle/.test(item.iconName)
	}

	// "Rain until 11 AM · high 18°, low 10°"
	readonly property string weatherDetail: {
		var parts = []
		if (isWet(weatherNow) && hourly.length > 1) {
			for (var i = 1; i < hourly.length; i++) {
				if (!isWet(hourly[i])) {
					var until = new Date(hourly[i].dt * 1000)
					parts.push(i18nc("%1 = time", "Rain until %1", LocaleFuncs.formatEventTime(until, { clock24h: appletConfig.clock24h })))
					break
				}
			}
		}
		if (todayForecast && todayForecast.temp) {
			parts.push(i18nc("today's high and low temperatures", "high %1°, low %2°", Math.ceil(todayForecast.temp.max), Math.floor(todayForecast.temp.min)))
		}
		return parts.join(" · ")
	}

	ColumnLayout {
		id: cardColumn
		anchors.left: parent.left
		anchors.right: parent.right
		anchors.top: parent.top
		anchors.margins: Kirigami.Units.largeSpacing * 1.5
		anchors.leftMargin: Kirigami.Units.largeSpacing * 2
		anchors.rightMargin: Kirigami.Units.largeSpacing * 2
		spacing: Kirigami.Units.largeSpacing

		RowLayout {
			visible: !!card.nextEvent
			spacing: Kirigami.Units.largeSpacing

			Rectangle {
				radius: height / 2
				color: Kirigami.Theme.highlightColor
				implicitHeight: badgeLabel.implicitHeight + 2
				implicitWidth: badgeLabel.implicitWidth + Kirigami.Units.largeSpacing * 1.5
				PlasmaComponents3.Label {
					id: badgeLabel
					anchors.centerIn: parent
					text: card.badgeText
					font.weight: Font.Bold
					font.pixelSize: Kirigami.Theme.smallFont.pixelSize
					color: Kirigami.Theme.highlightedTextColor
				}
			}
			PlasmaComponents3.Label {
				text: card.whenText
				opacity: 0.65
				font: Kirigami.Theme.smallFont
			}
		}

		PlasmaComponents3.Label {
			Layout.fillWidth: true
			text: card.nextEvent ? card.nextEvent.summary : i18n("No timed events this week")
			font.pixelSize: Math.round(Kirigami.Theme.defaultFont.pixelSize * 1.45)
			font.weight: card.nextEvent ? Font.DemiBold : Font.Normal
			opacity: card.nextEvent ? 1 : 0.65
			elide: Text.ElideRight
		}

		Kirigami.Separator {
			visible: card.showWeather
			Layout.fillWidth: true
		}

		RowLayout {
			visible: card.showWeather
			Layout.fillWidth: true
			spacing: Kirigami.Units.largeSpacing

			// Hovering the weather shows the wind.
			HoverHandler {
				id: weatherHover
			}
			PlasmaComponents3.ToolTip {
				readonly property string wind: WeatherFormat.windText(card.weatherNow || card.todayForecast, Plasmoid.configuration.weatherUnits)
				visible: weatherHover.hovered && wind !== ''
				delay: Kirigami.Units.toolTipDelay
				text: i18nc("label before the wind speed and direction", "Wind: %1", wind)
			}

			FontIcon {
				source: (card.weatherNow && card.weatherNow.iconName) || (card.todayForecast && card.todayForecast.iconName) || ''
				color: Kirigami.Theme.textColor
				showOutline: Plasmoid.configuration.showOutlines
				height: Kirigami.Units.iconSizes.smallMedium * 1.25
				Layout.preferredHeight: height
				Layout.preferredWidth: height * 1.3
			}

			ColumnLayout {
				spacing: 0
				Layout.fillWidth: true

				PlasmaComponents3.Label {
					Layout.fillWidth: true
					textFormat: Text.StyledText
					elide: Text.ElideRight
					text: {
						var w = card.weatherNow || card.todayForecast
						if (!w) {
							return ''
						}
						var t = typeof w.temp === 'number' ? '<b>' + Math.round(w.temp) + '°</b> ' : ''
						var d = w.description || ''
						return t + (d ? d.charAt(0).toUpperCase() + d.slice(1) : '')
					}
				}
				PlasmaComponents3.Label {
					Layout.fillWidth: true
					visible: text !== ''
					text: card.weatherDetail
					opacity: 0.65
					font: Kirigami.Theme.smallFont
					elide: Text.ElideRight
				}
				// The wind, right on the card (it's also in the hover tooltip).
				PlasmaComponents3.Label {
					Layout.fillWidth: true
					readonly property string wind: WeatherFormat.windText(card.weatherNow || card.todayForecast, Plasmoid.configuration.weatherUnits)
					visible: wind !== ''
					text: i18nc("label before the wind speed and direction", "Wind: %1", wind)
					opacity: 0.65
					font: Kirigami.Theme.smallFont
					elide: Text.ElideRight
				}
			}

			// Temperature over the next 12 hours.
			Canvas {
				id: trend
				visible: card.hourly.length > 2
				Layout.preferredWidth: Kirigami.Units.gridUnit * 5.3
				Layout.preferredHeight: Kirigami.Units.gridUnit * 1.8
				readonly property var temps: card.hourly.map(function(h) { return typeof h.temp === 'number' ? h.temp : 0 })
				onTempsChanged: requestPaint()
				onWidthChanged: requestPaint()
				onHeightChanged: requestPaint()
				onPaint: {
					var ctx = getContext("2d")
					ctx.reset()
					if (temps.length < 2) {
						return
					}
					var min = Math.min.apply(null, temps)
					var max = Math.max.apply(null, temps)
					var range = Math.max(1, max - min)
					var pad = 3
					ctx.strokeStyle = Kirigami.Theme.highlightColor
					ctx.lineWidth = 2
					ctx.lineJoin = "round"
					ctx.lineCap = "round"
					ctx.beginPath()
					for (var i = 0; i < temps.length; i++) {
						var x = pad + (width - pad * 2) * i / (temps.length - 1)
						var y = pad + (height - pad * 2) * (1 - (temps[i] - min) / range)
						if (i === 0) {
							ctx.moveTo(x, y)
						} else {
							ctx.lineTo(x, y)
						}
					}
					ctx.stroke()
				}
			}
		}

		WeatherStatus {
			visible: !card.showWeather && message !== ''
			Layout.fillWidth: true
		}
	}

	TapHandler {
		enabled: !!card.nextEvent && !!card.nextEvent.htmlLink
		onTapped: Qt.openUrlExternally(card.nextEvent.htmlLink)
	}
}
