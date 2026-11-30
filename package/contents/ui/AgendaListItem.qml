import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

import "Shared.js" as Shared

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

	// Each layout's design board styles the day heading differently (agendaView.agendaStyle):
	//   "plasma"  (B): "Today · Monday 30 November" and a divider line
	//   "today"   (A): "Today  Mon 30 Nov ........ Rain · 18° / 10°" over a hairline
	//   "compact" (C): "Today  Mon 30 Nov ............... 18° / 10°"
	readonly property string agendaStyle: agendaView.agendaStyle
	readonly property bool isTomorrow: {
		var tomorrow = new Date(timeModel.currentTime)
		tomorrow.setDate(tomorrow.getDate() + 1)
		return Shared.isSameDate(tomorrow, agendaItemDate)
	}

	ColumnLayout {
		id: dayHeading
		Layout.row: 0
		Layout.column: 0
		Layout.fillWidth: true
		spacing: Math.round(Kirigami.Units.smallSpacing / 2)

		RowLayout {
			visible: agendaListItem.agendaStyle === 'plasma'
			Layout.fillWidth: true
			spacing: Kirigami.Units.largeSpacing

			PlasmaComponents3.Label {
				text: {
					var dayText = Qt.formatDate(agendaItemDate, i18nc("agenda day heading date format", "dddd d MMMM"))
					if (agendaItemIsToday) {
						return i18nc("agenda heading for today, %1 = date", "Today · %1", dayText)
					} else if (agendaListItem.isTomorrow) {
						return i18nc("agenda heading for tomorrow, %1 = date", "Tomorrow · %1", dayText)
					}
					return dayText
				}
				font.weight: Font.Bold
				color: agendaItemIsToday ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
			}
			Rectangle {
				Layout.fillWidth: true
				Layout.alignment: Qt.AlignVCenter
				implicitHeight: 1
				color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
			}
		}

		RowLayout {
			visible: agendaListItem.agendaStyle !== 'plasma'
			Layout.fillWidth: true
			spacing: Kirigami.Units.smallSpacing

			PlasmaComponents3.Label {
				text: agendaItemIsToday ? i18n("Today")
					: agendaListItem.isTomorrow ? i18n("Tomorrow")
					: Qt.locale().dayName(agendaItemDate.getDay(), Locale.LongFormat)
				font.weight: Font.Bold
				color: agendaItemIsToday ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
			}
			PlasmaComponents3.Label {
				// "Mon 30 Nov" for today and tomorrow (the name above is a word), "2 Dec" after that
				text: Qt.formatDate(agendaItemDate, (agendaItemIsToday || agendaListItem.isTomorrow)
					? i18nc("agenda day heading short date, with weekday", "ddd d MMM")
					: i18nc("agenda day heading short date", "d MMM"))
				font: Kirigami.Theme.smallFont
				opacity: 0.65
				Layout.fillWidth: true
			}
			PlasmaComponents3.Label {
				visible: model.showWeather && plasmoid.configuration.widgetShowMeteogram
				text: {
					var temps = (isNaN(model.tempHigh) ? '?' : model.tempHigh + '°') + ' / ' + (isNaN(model.tempLow) ? '?' : model.tempLow + '°')
					return agendaListItem.agendaStyle === 'today' && model.weatherText
						? model.weatherText + ' · ' + temps
						: temps
				}
				font: Kirigami.Theme.smallFont
				opacity: 0.65
			}
		}

		Rectangle {
			visible: agendaListItem.agendaStyle === 'today'
			Layout.fillWidth: true
			implicitHeight: 1
			color: Qt.alpha(Kirigami.Theme.textColor, 0.08)
		}
	}

	function openNewEventForm() {
		newEventForm.active = true
	}

	ColumnLayout {
		Layout.alignment: Qt.AlignTop | Qt.AlignLeft
		Layout.row: 1
		Layout.column: 0
		Layout.fillWidth: true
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
