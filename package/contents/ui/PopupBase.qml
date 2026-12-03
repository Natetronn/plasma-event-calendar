import QtQuick
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

import "Shared.js" as Shared

// Shared behaviour of the redesigned popups (PopupStandard.qml, PopupCompact.qml): the API that
// main.qml and Logic.qml call on the popup, today/selection handling, and keeping the month view,
// agenda and weather in sync. Each layout points monthView/agendaView/messageWidget at its own items.
MouseArea {
	id: popupBase

	onClicked: focus = true

	property var eventModel
	property var agendaModel

	property Item monthView: null
	property Item agendaView: null
	property Item messageWidget: null

	// Logic.qml only fetches the hourly forecast while this is true.
	property bool showMeteogram: false

	// A desktop widget has no popup to keep open, so it gets no pin button.
	readonly property bool isDesktop: Plasmoid.location === PlasmaCore.Types.Floating

	signal weatherUpdated()
	// After the agenda and month view are repainted from new event data.
	signal uiUpdated()

	//--- Called by main.qml and Logic.qml
	function updateToday() {
		setToday(timeModel.currentTime)
	}

	function setToday(d) {
		if (!monthView) {
			return
		}
		monthView.today = d
		monthView.displayedDate = d
		monthView.currentDate = d
		scrollToSelection()
	}

	function scrollToSelection() {
		if (agendaView && monthView) {
			agendaView.scrollToDate(monthView.currentDate)
		}
	}

	function updateUI() {
		if (updateUITimer.running) {
			updateUITimer.running = false
		}
		agendaModel.parseGCalEvents(eventModel.eventsData)
		agendaModel.parseWeatherForecast(logic.dailyWeatherData)
		if (monthView) {
			monthView.parseGCalEvents(eventModel.eventsData)
		}
		if (agendaView) {
			var next = Shared.findNextEvent(eventModel.eventsData.items, new Date(timeModel.currentTime), 1)
			agendaView.nextEventId = next ? next.id : ""
		}
		scrollToSelection()
		uiUpdated()
	}

	function deferredUpdateUI() {
		updateUITimer.restart()
	}

	function updateMeteogram() {
		weatherUpdated()
	}

	function showError(msg) {
		if (messageWidget) {
			messageWidget.warn(msg)
		}
	}

	function clearError() {
		if (messageWidget) {
			messageWidget.close()
		}
	}

	Timer {
		id: updateUITimer
		interval: 100
		onTriggered: popupBase.updateUI()
	}

	//--- Opening the popup
	property bool isExpanded: root.expanded
	onIsExpandedChanged: {
		if (!isExpanded) {
			return
		}
		updateToday()
		logic.updateWeather()
		if (showMeteogram && logic.hourlyWeatherData.list.length === 0) {
			logic.updateHourlyWeather()
		}
		// Data fetched while the popup was closed never reaches it (fetch callbacks only update
		// an existing popup), so repaint from what's already loaded every time it opens.
		updateUI()
		updateMeteogram()
	}

	Connections {
		target: timeModel
		function onDateChanged() {
			popupBase.updateToday()
		}
	}

	//--- Month view <-> agenda
	Connections {
		target: popupBase.monthView
		ignoreUnknownSignals: true
		function onDateSelected() {
			popupBase.scrollToSelection()
		}
		function onDisplayedDateChanged() {
			var startOfMonth = new Date(popupBase.monthView.displayedDate)
			startOfMonth.setDate(1)
			popupBase.agendaModel.currentMonth = new Date(startOfMonth)
			logic.updateEvents()
		}
		function onDayDoubleClicked(dayData) {
			var date = new Date(dayData.yearNumber, dayData.monthNumber - 1, dayData.dayNumber)
			if (Plasmoid.configuration.monthDayDoubleClick === 'GoogleCalWeb') {
				Shared.openGoogleCalendarNewEventUrl(date)
			}
		}
	}

	//--- New event form in the agenda
	Connections {
		target: popupBase.agendaView
		ignoreUnknownSignals: true
		function onNewEventFormOpened(agendaItem, calendarSelector) {
			var selectedCalendarId = ""
			if (Plasmoid.configuration.agendaNewEventRememberCalendar) {
				selectedCalendarId = Plasmoid.configuration.agendaNewEventLastCalendarId
			}
			calendarSelector.populate(popupBase.eventModel.getCalendarList(), selectedCalendarId)
		}
		function onSubmitNewEventForm(calendarId, date, text) {
			popupBase.eventModel.createEvent(calendarId, date, text)
		}
	}
}
