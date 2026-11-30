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

	// Redesigned layouts: one heading per day ("Today · Monday 30 November") with a divider and
	// an add-event button, instead of the old weather and date columns.
	RowLayout {
		id: dayHeading
		visible: appletConfig.modernAgenda
		Layout.row: 0
		Layout.column: 0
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
