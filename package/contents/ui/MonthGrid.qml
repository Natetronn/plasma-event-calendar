import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

import "LocaleFuncs.js" as LocaleFuncs
import "Shared.js" as Shared

// The redesigned layouts' month calendar, drawn to the design boards' sizes rather than scaling
// text with the cell size. Two looks:
//   "plasma" (layout B): "November" + muted "2026", a Today button, rounded cells with today
//                        tinted and outlined in the accent colour, a dot per calendar colour.
//   "today"  (layout A): "November 2026", weekday initials, today as a filled accent circle,
//                        a single dot under days with events.
// API: today, displayedDate, currentDate, parseGCalEvents(), dateSelected/dateClicked/dayDoubleClicked.
// Also the date picker in the event editor (DateSelector).
ColumnLayout {
	id: grid

	property string gridStyle: "plasma"
	readonly property bool plasmaStyle: gridStyle === "plasma"

	property date today: new Date()
	property date displayedDate: new Date()
	property date currentDate: new Date()

	signal dateSelected(date selectedDate)
	signal dateClicked(date clickedDate)
	signal dayDoubleClicked(var dayData)

	// date string -> [colours] of that day's events (up to 3), and -> [events] for the tooltip
	property var eventColorsByDay: ({})
	property var eventsByDay: ({})

	// Configure > Calendar > First day of week (-1 = follow the locale). Qt: 0..6, Sunday = 0 or 7.
	readonly property int firstDayOfWeek: Plasmoid.configuration.firstDayOfWeek >= 0
		? Plasmoid.configuration.firstDayOfWeek
		: Qt.locale().firstDayOfWeek % 7
	readonly property int cellHeight: plasmaStyle ? Math.round(Kirigami.Units.gridUnit * 2.6) : Math.round(Kirigami.Units.gridUnit * 2.1)

	spacing: Kirigami.Units.smallSpacing

	function dayKey(d) {
		return d.getFullYear() + '-' + (d.getMonth() + 1) + '-' + d.getDate()
	}

	// Mark which days have events, and in which calendar colours (up to 3 distinct).
	function parseGCalEvents(data) {
		var map = {}
		var events = {}
		var items = (data && data.items) || []
		for (var i = 0; i < items.length; i++) {
			var e = items[i]
			if (!e.startDateTime || !e.endDateTime) {
				continue
			}
			var start = new Date(e.startDateTime.getFullYear(), e.startDateTime.getMonth(), e.startDateTime.getDate())
			var end = new Date(e.endDateTime.getFullYear(), e.endDateTime.getMonth(), e.endDateTime.getDate())
			if (e.end && e.end.date) {
				end.setDate(end.getDate() - 1) // all-day events end at midnight of the next day
			}
			if (end < start) {
				end = new Date(start)
			}
			var color = e.backgroundColor || Kirigami.Theme.highlightColor
			for (var d = new Date(start); d <= end; d.setDate(d.getDate() + 1)) {
				var key = dayKey(d)
				var list = map[key] || []
				if (list.indexOf(color) < 0 && list.length < 3) {
					list.push(color)
				}
				map[key] = list
				var dayEvents = events[key] || []
				dayEvents.push(e)
				events[key] = dayEvents
			}
		}
		eventColorsByDay = map
		eventsByDay = events
	}

	// The cells for the displayed month: whole weeks, starting on the locale's first day.
	readonly property var days: {
		var first = new Date(displayedDate.getFullYear(), displayedDate.getMonth(), 1)
		var offset = (first.getDay() - firstDayOfWeek + 7) % 7
		var start = new Date(first.getFullYear(), first.getMonth(), 1 - offset)
		var lastOfMonth = new Date(displayedDate.getFullYear(), displayedDate.getMonth() + 1, 0)
		var weeks = Math.ceil((offset + lastOfMonth.getDate()) / 7)
		var out = []
		for (var i = 0; i < weeks * 7; i++) {
			out.push(new Date(start.getFullYear(), start.getMonth(), start.getDate() + i))
		}
		return out
	}

	// The hover tooltip's list: a coloured square, the title and the time, one event per line.
	function tooltipBody(day) {
		var list = eventsByDay[dayKey(day)] || []
		var lines = []
		for (var i = 0; i < list.length; i++) {
			var e = list[i]
			var title = Shared.escapeHtml(e.summary || i18n("(No title)"))
			var when = LocaleFuncs.formatEventDuration(e, { relativeDate: day, clock24h: appletConfig.clock24h })
			lines.push('<font color="' + (e.backgroundColor || Kirigami.Theme.highlightColor) + '">■</font> <b>' + title + '</b>  ' + Shared.escapeHtml(when))
		}
		return lines.join('<br>')
	}

	function showMonth(delta) {
		displayedDate = new Date(displayedDate.getFullYear(), displayedDate.getMonth() + delta, 1)
	}
	function resetToToday() {
		displayedDate = new Date(today)
		currentDate = new Date(today)
		dateSelected(currentDate)
	}

	//--- Header
	RowLayout {
		Layout.fillWidth: true
		Layout.bottomMargin: grid.plasmaStyle ? Kirigami.Units.smallSpacing : 0
		spacing: Kirigami.Units.smallSpacing

		PlasmaComponents3.Label {
			text: grid.plasmaStyle ? Qt.locale().standaloneMonthName(grid.displayedDate.getMonth(), Locale.LongFormat) : Qt.formatDate(grid.displayedDate, "MMMM yyyy")
			font.pixelSize: grid.plasmaStyle ? Math.round(Kirigami.Theme.defaultFont.pixelSize * 1.45) : Math.round(Kirigami.Theme.defaultFont.pixelSize * 1.08)
			font.weight: Font.DemiBold
		}
		PlasmaComponents3.Label {
			visible: grid.plasmaStyle
			text: grid.displayedDate.getFullYear()
			font.pixelSize: Math.round(Kirigami.Theme.defaultFont.pixelSize * 1.45)
			opacity: 0.6
		}
		Item {
			Layout.fillWidth: true
		}
		PlasmaComponents3.ToolButton {
			icon.name: "go-previous"
			display: PlasmaComponents3.AbstractButton.IconOnly
			text: i18n("Previous month")
			onClicked: grid.showMonth(-1)
		}
		PlasmaComponents3.Button {
			visible: grid.plasmaStyle
			text: i18n("Today")
			onClicked: grid.resetToToday()
		}
		PlasmaComponents3.ToolButton {
			icon.name: "go-next"
			display: PlasmaComponents3.AbstractButton.IconOnly
			text: i18n("Next month")
			onClicked: grid.showMonth(1)
		}
	}

	//--- Weekday names
	GridLayout {
		Layout.fillWidth: true
		columns: 7
		columnSpacing: 2
		rowSpacing: 2

		Repeater {
			model: 7
			PlasmaComponents3.Label {
				Layout.fillWidth: true
				Layout.preferredWidth: 1
				horizontalAlignment: Text.AlignHCenter
				readonly property int weekday: (grid.firstDayOfWeek + index) % 7 // 0 = Sunday
				text: {
					var name = Qt.locale().dayName(weekday === 0 ? 7 : weekday, Locale.ShortFormat)
					return grid.plasmaStyle ? name : name.charAt(0)
				}
				font: Kirigami.Theme.smallFont
				opacity: 0.6
			}
		}

		//--- Days
		Repeater {
			model: grid.days

			MouseArea {
				id: cell
				Layout.fillWidth: true
				Layout.preferredWidth: 1
				Layout.preferredHeight: grid.cellHeight
				hoverEnabled: true

				readonly property date day: modelData
				readonly property bool isToday: Shared.isSameDate(day, grid.today)
				readonly property bool isSelected: Shared.isSameDate(day, grid.currentDate)
				readonly property bool otherMonth: day.getMonth() !== grid.displayedDate.getMonth()
				readonly property var colors: grid.eventColorsByDay[grid.dayKey(day)] || []

				onClicked: {
					grid.currentDate = new Date(day)
					if (otherMonth) {
						grid.displayedDate = new Date(day.getFullYear(), day.getMonth(), 1)
					}
					grid.dateSelected(grid.currentDate)
					grid.dateClicked(grid.currentDate)
				}
				onDoubleClicked: grid.dayDoubleClicked({
					yearNumber: day.getFullYear(),
					monthNumber: day.getMonth() + 1,
					dayNumber: day.getDate(),
				})

				// Hovering a day with events lists them (built only while hovered).
				PlasmaCore.ToolTipArea {
					id: dayTooltip
					anchors.fill: parent
					active: cell.colors.length > 0
					mainText: dayTooltip.containsMouse ? Qt.formatDate(cell.day, Qt.locale().dateFormat(Locale.LongFormat)) : ""
					subText: dayTooltip.containsMouse ? grid.tooltipBody(cell.day) : ""
				}

				// B: rounded cell, tinted + outlined for today, outlined for the selected day.
				Rectangle {
					visible: grid.plasmaStyle
					anchors.fill: parent
					anchors.margins: 1
					radius: Kirigami.Units.cornerRadius * 1.5
					color: cell.isToday ? Qt.alpha(Kirigami.Theme.highlightColor, cell.containsMouse ? 0.3 : 0.2)
						: cell.containsMouse ? Qt.alpha(Kirigami.Theme.textColor, 0.07) : "transparent"
					border.width: cell.isToday || cell.isSelected ? 1 : 0
					border.color: cell.isToday ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.35)
				}

				// A: a circle behind the number; filled accent for today, outline when selected.
				Rectangle {
					visible: !grid.plasmaStyle
					width: Math.round(Kirigami.Units.gridUnit * 1.55)
					height: width
					radius: width / 2
					anchors.horizontalCenter: parent.horizontalCenter
					y: Math.round((parent.height - height) / 2) - 3
					color: cell.isToday ? Kirigami.Theme.highlightColor
						: cell.containsMouse ? Qt.alpha(Kirigami.Theme.textColor, 0.08) : "transparent"
					border.width: cell.isSelected && !cell.isToday ? 1 : 0
					border.color: Qt.alpha(Kirigami.Theme.textColor, 0.4)
				}

				PlasmaComponents3.Label {
					anchors.horizontalCenter: parent.horizontalCenter
					y: grid.plasmaStyle ? Math.round(parent.height * 0.18) : Math.round((parent.height - height) / 2) - 3
					text: cell.day.getDate()
					font.pixelSize: grid.plasmaStyle ? Math.round(Kirigami.Theme.defaultFont.pixelSize * 1.1) : Kirigami.Theme.defaultFont.pixelSize
					font.weight: cell.isToday ? Font.Bold : Font.Normal
					color: !grid.plasmaStyle && cell.isToday ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
					opacity: cell.otherMonth && !cell.isToday ? 0.5 : 1
				}

				Row {
					anchors.horizontalCenter: parent.horizontalCenter
					anchors.bottom: parent.bottom
					anchors.bottomMargin: grid.plasmaStyle ? Math.round(parent.height * 0.16) : 2
					spacing: 3
					visible: !(cell.isToday && !grid.plasmaStyle)

					Repeater {
						// A shows one dot; B one per calendar colour.
						model: grid.plasmaStyle ? cell.colors : cell.colors.slice(0, 1)
						Rectangle {
							width: 5
							height: 5
							radius: 2.5
							color: modelData
						}
					}
				}
			}
		}
	}

	// Scroll over the month to change months.
	WheelHandler {
		onWheel: function(event) {
			var delta = event.angleDelta.y || event.angleDelta.x
			if (delta > 0) {
				grid.showMonth(-1)
			} else if (delta < 0) {
				grid.showMonth(1)
			}
		}
	}
}
