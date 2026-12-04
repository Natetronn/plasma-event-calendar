import QtQuick
import org.kde.plasma.components as PlasmaComponents3

PlasmaComponents3.ComboBox {
	id: calendarSelector
	model: [
		{ text: i18n("[No Calendars]") }
	]
	textRole: "text"

	readonly property var selectedCalendar: currentIndex >= 0 ? model[currentIndex] : null
	readonly property var selectedCalendarId: selectedCalendar ? selectedCalendar.id : null
	readonly property bool selectedIsTasklist: selectedCalendar ? selectedCalendar.isTasklist : false

	function populate(calendarList, initialCalendarId) {
		// logger.debug('CalendarSelector.populate')
		// logger.debugJSON('calendarList', calendarList)
		var list = []
		var selectedIndex = 0
		calendarList.forEach(function(calendar){
			var canEditCalendar = calendar.accessRole === 'writer' || calendar.accessRole === 'owner'
			var isSelected = calendar.id === initialCalendarId

			if (isSelected) {
				selectedIndex = list.length // set index after insertion
			}

			if (canEditCalendar || isSelected) {
				list.push({
					'calendarId': calendar.id,
					// Say what gets created: Google's name for a calendar (often an email address)
					// doesn't tell an event from a task. A name given in the settings is shown
					// as it is: the user chose it, and "Event in Event" would read oddly.
					'text': calendar.hasLabel ? calendar.summary
						: calendar.isTasklist
						? i18nc("calendar picker: create a task in the task list %1", "Task in %1", calendar.summary)
						: i18nc("calendar picker: create an event in the calendar %1", "Event in %1", calendar.summary),
					'backgroundColor': calendar.backgroundColor,
					'isTasklist': calendar.isTasklist,
				})
			}
		})
		if (list.length === 0) {
			list.push({ text: i18n("[No Calendars]") })
		}
		calendarSelector.model = list
		calendarSelector.currentIndex = selectedIndex
	}
}
