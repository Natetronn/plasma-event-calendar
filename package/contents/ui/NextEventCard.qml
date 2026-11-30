import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

import "LocaleFuncs.js" as LocaleFuncs
import "Shared.js" as Shared
import "./weather/WeatherApi.js" as WeatherApi

// "Up next" card for the Compact layout: the next timed event with a countdown, and today's
// weather (now, plus the day's high and low) underneath. Call refresh() when events change.
Rectangle {
	id: card

	radius: Kirigami.Units.cornerRadius * 2
	color: Qt.alpha(Kirigami.Theme.textColor, 0.06)
	implicitHeight: cardColumn.implicitHeight + Kirigami.Units.largeSpacing * 2

	property var nextEvent: null
	property string badgeText: ""
	property string whenText: ""

	function refresh() {
		var now = new Date(timeModel.currentTime)
		var items = (eventModel.eventsData && eventModel.eventsData.items) || []
		var best = null
		for (var i = 0; i < items.length; i++) {
			var e = items[i]
			if (!e.startDateTime || !e.endDateTime || (e.start && e.start.date)) {
				continue // all-day events aren't "up next"
			}
			if (e.endDateTime <= now) {
				continue
			}
			if (!best || e.startDateTime < best.startDateTime) {
				best = e
			}
		}
		// Only look a week ahead; beyond that "up next" isn't useful.
		var limit = new Date(now)
		limit.setDate(limit.getDate() + 7)
		if (best && best.startDateTime > limit) {
			best = null
		}
		nextEvent = best
		if (!best) {
			badgeText = ""
			whenText = ""
			return
		}

		var args = { clock24h: appletConfig.clock24h }
		var timeRange = LocaleFuncs.formatEventTime(best.startDateTime, args) + " – " + LocaleFuncs.formatEventTime(best.endDateTime, args)
		var minutes = Math.round((best.startDateTime - now) / 60000)
		if (best.startDateTime <= now) {
			badgeText = i18nc("event is happening now", "Now")
			whenText = timeRange
		} else if (Shared.isSameDate(best.startDateTime, now)) {
			badgeText = minutes < 60
				? i18nc("event starts in %1 minutes", "In %1 min", Math.max(1, minutes))
				: i18nc("event starts in %1 hours", "In %1 h", Math.round(minutes / 60))
			whenText = timeRange
		} else {
			var tomorrow = new Date(now)
			tomorrow.setDate(tomorrow.getDate() + 1)
			badgeText = Shared.isSameDate(best.startDateTime, tomorrow)
				? i18n("Tomorrow")
				: Qt.formatDate(best.startDateTime, "dddd")
			whenText = timeRange
		}
	}

	Connections {
		target: timeModel
		function onMinuteChanged() { card.refresh() }
		function onLoaded() { card.refresh() }
	}
	Component.onCompleted: refresh()

	// Today's daily forecast (high/low), if loaded.
	readonly property var todayForecast: {
		var list = (logic.dailyWeatherData && logic.dailyWeatherData.list) || []
		for (var i = 0; i < list.length; i++) {
			if (Shared.isSameDate(new Date(list[i].dt * 1000), timeModel.currentTime)) {
				return list[i]
			}
		}
		return null
	}
	readonly property var weatherNow: logic.currentWeatherData
	readonly property bool showWeather: WeatherApi.weatherIsSetup(plasmoid.configuration) && plasmoid.configuration.widgetShowMeteogram && (!!weatherNow || !!todayForecast)

	ColumnLayout {
		id: cardColumn
		anchors.fill: parent
		anchors.margins: Kirigami.Units.largeSpacing
		spacing: Kirigami.Units.smallSpacing

		RowLayout {
			visible: !!card.nextEvent
			spacing: Kirigami.Units.smallSpacing

			Rectangle {
				radius: height / 2
				color: Kirigami.Theme.highlightColor
				implicitHeight: badgeLabel.implicitHeight + 2
				implicitWidth: badgeLabel.implicitWidth + Kirigami.Units.largeSpacing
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
				opacity: 0.7
				font: Kirigami.Theme.smallFont
			}
		}

		PlasmaComponents3.Label {
			Layout.fillWidth: true
			text: card.nextEvent ? card.nextEvent.summary : i18n("Nothing coming up this week")
			font.pixelSize: Math.round(Kirigami.Theme.defaultFont.pixelSize * 1.4)
			font.weight: card.nextEvent ? Font.DemiBold : Font.Normal
			opacity: card.nextEvent ? 1 : 0.7
			elide: Text.ElideRight
		}

		Kirigami.Separator {
			visible: card.showWeather
			Layout.fillWidth: true
			Layout.topMargin: Kirigami.Units.smallSpacing
		}

		RowLayout {
			visible: card.showWeather
			spacing: Kirigami.Units.largeSpacing

			FontIcon {
				source: (card.weatherNow && card.weatherNow.iconName) || (card.todayForecast && card.todayForecast.iconName) || 'weather-severe-alert'
				color: Kirigami.Theme.textColor
				showOutline: plasmoid.configuration.showOutlines
				height: Kirigami.Units.iconSizes.medium
				Layout.preferredHeight: Kirigami.Units.iconSizes.medium
				Layout.preferredWidth: Kirigami.Units.iconSizes.medium * 1.4
			}

			ColumnLayout {
				spacing: 0
				Layout.fillWidth: true

				PlasmaComponents3.Label {
					Layout.fillWidth: true
					textFormat: Text.StyledText
					elide: Text.ElideRight
					text: {
						var w = card.weatherNow
						if (!w) {
							return card.todayForecast ? (card.todayForecast.description || '') : ''
						}
						var t = typeof w.temp === 'number' ? Math.round(w.temp) + '°' : ''
						return '<b>' + t + '</b> ' + (w.description || '')
					}
				}
				PlasmaComponents3.Label {
					visible: !!card.todayForecast
					text: {
						var f = card.todayForecast
						if (!f || !f.temp) {
							return ''
						}
						return i18nc("today's forecast high and low temperatures", "High %1° · Low %2°", Math.ceil(f.temp.max), Math.floor(f.temp.min))
					}
					opacity: 0.7
					font: Kirigami.Theme.smallFont
				}
			}
		}
	}

	TapHandler {
		enabled: !!card.nextEvent && !!card.nextEvent.htmlLink
		onTapped: Qt.openUrlExternally(card.nextEvent.htmlLink)
	}
}
