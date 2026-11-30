import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

import "Shared.js" as Shared
import "./weather/WeatherApi.js" as WeatherApi

GridLayout {
	id: agendaListItem
	readonly property int agendaItemIndex: index
	columnSpacing: 0
	property var agendaItemEvents: model.events
	property var agendaItemTasks: model.tasks
	property date agendaItemDate: model.date
	property bool agendaItemIsToday: false
	function checkIfToday() {
		agendaItemIsToday = timeModel.currentTime && model.date ? Shared.isSameDate(timeModel.currentTime, model.date) : false
		// console.log('checkIfToday()', agendaListItem.agendaItemIsToday, timeModel.currentTime, model.date)
	}
	Component.onCompleted: agendaListItem.checkIfToday()
	Connections {
		target: timeModel
		function onLoaded() { agendaListItem.checkIfToday() }
		function onDateChanged() { agendaListItem.checkIfToday() }
	}
	property bool agendaItemInProgress: agendaItemIsToday

	// Redesigned layouts list only days that have something on them (plus today, and a day
	// whose add-event form is open); the forecast row covers the weather the old layout
	// showed for every day.
	readonly property bool isEmptyDay: eventsRepeater.count + tasksRepeater.count === 0
	visible: !appletConfig.modernAgenda || !isEmptyDay || agendaItemIsToday || newEventForm.active
	property bool weatherOnRight: plasmoid.configuration.agendaWeatherOnRight
	property alias tasksRepeater: tasksRepeater
	property alias eventsRepeater: eventsRepeater

	Connections {
		target: agendaModel
		function onPopulatingChanged() {
			if (!agendaModel.populating) {
				agendaListItem.reset()
			}
		}
	}
	function reset() {
		newEventForm.active = false
		agendaListItem.checkIfToday()
	}

	// readonly property int itemOffset: agendaScrollView.getItemOffsetY(index)
	// readonly property int scrollOffset: agendaScrollView.scrollY - itemOffset
	// readonly property bool isCurrentItem: 0 <= scrollOffset && scrollOffset < height
	// onItemOffsetChanged: console.log(index, 'itemOffset', itemOffset)

	// Redesigned layouts: one heading per day ("Today · Monday 30 November") with a divider and
	// an add-event button, instead of the old weather and date columns.
	RowLayout {
		id: dayHeading
		visible: appletConfig.modernAgenda
		Layout.row: 0
		Layout.column: 0
		Layout.columnSpan: 3
		Layout.fillWidth: true
		spacing: Kirigami.Units.smallSpacing

		PlasmaComponents3.Label {
			text: {
				var dayText = Qt.formatDate(agendaItemDate, i18nc("agenda day heading date format", "dddd d MMMM"))
				if (agendaItemIsToday) {
					return i18nc("agenda heading for today, %1 = date", "Today · %1", dayText)
				}
				var tomorrow = new Date(timeModel.currentTime)
				tomorrow.setDate(tomorrow.getDate() + 1)
				if (Shared.isSameDate(tomorrow, agendaItemDate)) {
					return i18nc("agenda heading for tomorrow, %1 = date", "Tomorrow · %1", dayText)
				}
				return dayText
			}
			font.weight: Font.Bold
			font.pixelSize: appletConfig.agendaFontSize
			color: agendaItemIsToday ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
		}
		Rectangle {
			Layout.fillWidth: true
			Layout.alignment: Qt.AlignVCenter
			implicitHeight: 1
			color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
		}
		PlasmaComponents3.ToolButton {
			icon.name: "list-add"
			display: PlasmaComponents3.AbstractButton.IconOnly
			text: i18n("New event")
			implicitWidth: Kirigami.Units.iconSizes.small + Kirigami.Units.smallSpacing * 2
			implicitHeight: implicitWidth
			onClicked: newEventForm.active = !newEventForm.active
			PlasmaComponents3.ToolTip.text: text
			PlasmaComponents3.ToolTip.visible: hovered
			PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
		}
	}

	function openNewEventForm() {
		newEventForm.active = true
	}

	LinkRect {
		visible: agendaModel.showDailyWeather && !appletConfig.modernAgenda
		Layout.alignment: Qt.AlignTop
		Layout.row: 1
		Layout.column: weatherOnRight ? 2 : 0
		Layout.minimumWidth: appletConfig.agendaDateColumnWidth
		implicitWidth: itemWeatherColumn.implicitWidth
		onWidthChanged: {
			if (width > appletConfig.agendaDateColumnWidth) {
				appletConfig.agendaDateColumnWidth = width
			}
		}
		implicitHeight: itemWeatherColumn.implicitHeight

		// readonly property int maxOffset: agendaListItem.height - height
		// Layout.topMargin: agendaListItem.isCurrentItem ? Math.min(maxOffset, agendaListItem.scrollOffset) : 0

		ColumnLayout {
			id: itemWeatherColumn
			Layout.alignment: Qt.AlignTop
			spacing: 0
			anchors.horizontalCenter: parent.horizontalCenter

			FontIcon {
				visible: showWeather && plasmoid.configuration.agendaWeatherShowIcon
				color: agendaItemIsToday ? inProgressColor : Kirigami.Theme.textColor
				source: weatherIcon
				height: appletConfig.agendaWeatherIconSize
				showOutline: plasmoid.configuration.showOutlines
				Layout.fillWidth: true
			}

			PlasmaComponents3.Label {
				id: itemWeatherText
				visible: showWeather && plasmoid.configuration.agendaWeatherShowText
				text: weatherText
				color: agendaItemIsToday ? inProgressColor : Kirigami.Theme.textColor
				opacity: agendaItemIsToday ? 1 : 0.75
				font.pointSize: -1
				font.pixelSize: appletConfig.agendaFontSize
				font.weight: agendaItemIsToday ? inProgressFontWeight : Font.Normal
				Layout.alignment: Qt.AlignHCenter
			}

			PlasmaComponents3.Label {
				id: itemWeatherTemps
				visible: showWeather
				text: {
					var high = isNaN(model.tempHigh) ? '?' : model.tempHigh + '°'
					var low = isNaN(model.tempLow) ? '?' : model.tempLow + '°'
					return high + ' | ' + low
				}
				color: agendaItemIsToday ? inProgressColor : Kirigami.Theme.textColor
				opacity: agendaItemIsToday ? 1 : 0.75
				font.pointSize: -1
				font.pixelSize: appletConfig.agendaFontSize
				font.weight: agendaItemIsToday ? inProgressFontWeight : Font.Normal
				Layout.alignment: Qt.AlignHCenter
			}
		}

		tooltipMainText: weatherDescription
		tooltipSubText: weatherNotes

		onLeftClicked: {
			// console.log('agendaItem.date.clicked', date)
			if (true) {
				// agenda_weather_clicked == "browser_viewcityforecast"
				WeatherApi.openCityUrl(plasmoid.configuration)
			}
		}
	}

	LinkRect {
		visible: !appletConfig.modernAgenda
		Layout.alignment: Qt.AlignTop
		Layout.row: 1
		Layout.column: weatherOnRight ? 0 : 1
		implicitWidth: appletConfig.agendaDateColumnWidth

		// readonly property int maxOffset: agendaListItem.height - height
		// Layout.topMargin: agendaListItem.isCurrentItem ? Math.min(maxOffset, agendaListItem.scrollOffset) : 0

		ColumnLayout {
			id: itemDateColumn
			anchors.left: parent.left
			anchors.right: parent.right
			anchors.leftMargin: appletConfig.agendaColumnSpacing
			anchors.rightMargin: appletConfig.agendaColumnSpacing
			spacing: 0

			PlasmaComponents3.Label {
				id: itemDate
				text: Qt.formatDateTime(date, i18nc("agenda date format line 1", "MMM d"))
				color: agendaItemIsToday ? inProgressColor : Kirigami.Theme.textColor
				opacity: agendaItemIsToday ? 1 : 0.75
				font.pointSize: -1
				font.pixelSize: appletConfig.agendaFontSize
				font.weight: agendaItemIsToday ? inProgressFontWeight : Font.Normal
				Layout.fillWidth: true
				horizontalAlignment: Text.AlignRight
			}

			PlasmaComponents3.Label {
				id: itemDay
				text: Qt.formatDateTime(date, i18nc("agenda date format line 2", "ddd"))
				color: agendaItemIsToday ? inProgressColor : Kirigami.Theme.textColor
				opacity: agendaItemIsToday ? 1 : 0.5
				font.pointSize: -1
				font.pixelSize: appletConfig.agendaFontSize
				font.weight: agendaItemIsToday ? inProgressFontWeight : Font.Normal
				Layout.fillWidth: true
				horizontalAlignment: Text.AlignRight
			}
		}

		onLeftClicked: {
			// console.log('agendaItem.date.leftClicked', date)
			if (false) {
				// agenda_date_clicked == "browser_newevent"
				Shared.openGoogleCalendarNewEventUrl(date)
			} else if (true) {
				// agenda_date_clicked == "agenda_newevent"
				newEventForm.active = !newEventForm.active
			}
		}
	}

	ColumnLayout {
		Layout.alignment: Qt.AlignTop | Qt.AlignLeft
		Layout.row: 1
		Layout.column: weatherOnRight ? 1 : 2
		Layout.fillWidth: appletConfig.modernAgenda
		spacing: appletConfig.agendaEventSpacing

		NewEventForm {
			id: newEventForm
			Layout.fillWidth: true
		}

		PlasmaComponents3.Label {
			visible: appletConfig.modernAgenda && agendaListItem.isEmptyDay && !newEventForm.active
			Layout.leftMargin: appletConfig.agendaTimeColumnWidth + Kirigami.Units.smallSpacing * 2
			text: i18n("Nothing scheduled")
			opacity: 0.6
			font.pixelSize: appletConfig.agendaFontSize
		}

		ColumnLayout {
			id: eventsLayout
			spacing: appletConfig.agendaEventSpacing
			Layout.fillWidth: true

			Repeater {
				id: eventsRepeater
				model: agendaItemEvents

				delegate: AgendaEventItem {
					id: agendaEventItem
					width: parent.width
				}
			}

			Repeater {
				id: tasksRepeater
				model: agendaItemTasks

				delegate: AgendaTaskItem {
					id: agendaTaskItem
					width: parent.width
				}
			}
		}

	}

	function indexOfEvent(eventId) {
		for (var i = 0; i < eventsRepeater.model.length; i++) {
			var event = eventsRepeater.model[i]
			if (event.id === eventId) {
				return i
			}
		}
		for (var i = 0; i < tasksRepeater.model.length; i++) {
			var task = tasksRepeater.model[i]
			if (task.id === eventId) {
				return eventsRepeater.model.length + i
			}
		}
		return -1
	}

	function getEventOffset(index) {
		var yOffset = newEventForm.height
		for (var i = 0; i < index && i < eventsRepeater.count; i++) {
			var item = eventsRepeater.itemAt(i)
			if (i > 0) {
				yOffset += eventsLayout.spacing
			}
			yOffset += item.height
		}
		for (var i = 0; i < tasksRepeater.count; i++) {
			var item = tasksRepeater.itemAt(i)
			var eventIndex = eventsRepeater.count + i
			if (eventIndex >= index) {
				break
			}
			if (i > 0 || eventsRepeater.count > 0) {
				yOffset += eventsLayout.spacing
			}
			yOffset += item.height
		}
		return yOffset
	}
}
