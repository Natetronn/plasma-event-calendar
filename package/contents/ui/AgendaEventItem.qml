import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

import "LocaleFuncs.js" as LocaleFuncs
import "Shared.js" as Shared

LinkRect {
	id: agendaEventItem
	readonly property int eventItemIndex: index
	Layout.fillWidth: true
	implicitHeight: contents.implicitHeight + rowPadding * 2

	property bool eventItemInProgress: false
	function checkIfInProgress() {
		if (model.startDateTime && timeModel.currentTime && model.endDateTime) {
			eventItemInProgress = model.startDateTime <= timeModel.currentTime && timeModel.currentTime <= model.endDateTime
		} else {
			eventItemInProgress = false
		}
		// console.log('checkIfInProgress()', model.start, timeModel.currentTime, model.end)
	}
	Connections {
		target: timeModel
		function onLoaded() { agendaEventItem.checkIfInProgress() }
		function onMinuteChanged() { agendaEventItem.checkIfInProgress() }
	}
	Component.onCompleted: {
		agendaEventItem.checkIfInProgress()

		//--- Debugging
		// editEventForm.active = eventItemInProgress && !model.startDateTime
	}

	property alias isEditing: editEventForm.active
	enabled: !isEditing

	readonly property string eventTimestamp: LocaleFuncs.formatEventDuration(model, {
		relativeDate: agendaItemDate,
		clock24h: appletConfig.clock24h,
	})
	readonly property bool isAllDay: eventTimestamp === i18n("All Day") // TODO: Remove string comparison.
	// All-day events (including multi-day ones, which the string check above misses) have a
	// start date but no start time.
	readonly property bool isAllDayEvent: isAllDay || !!(model.start && model.start.date)
	readonly property bool isCondensed: plasmoid.configuration.agendaCondensedAllDayEvent && isAllDay

	// The design board this row follows: "plasma" (B), "today" (A) or "compact" (C).
	readonly property string agendaStyle: agendaView.agendaStyle
	readonly property bool isPast: !!model.endDateTime && model.endDateTime < timeModel.currentTime
	readonly property string externalLink: model.hangoutLink || model.conferenceData && model.conferenceData.entryPoints && model.conferenceData.entryPoints[0].uri || ''
	readonly property string conferenceName: (model.conferenceData && model.conferenceData.conferenceSolution && model.conferenceData.conferenceSolution.name) || (externalLink ? i18n("Video call") : '')
	readonly property string startTimeText: {
		if (isAllDayEvent || !model.startDateTime) {
			return i18n("All day")
		}
		if (!Shared.isSameDate(model.startDateTime, agendaItemDate)) {
			return i18nc("event continues from an earlier day", "Continues")
		}
		return LocaleFuncs.formatEventTime(model.startDateTime, { clock24h: appletConfig.clock24h })
	}
	// "in 25 min" on the next upcoming event (today style).
	readonly property string startsInText: {
		if (agendaStyle !== 'today' || model.id !== agendaView.nextEventId || !model.startDateTime) {
			return ''
		}
		var minutes = Math.round((model.startDateTime - timeModel.currentTime) / 60000)
		if (minutes <= 0) {
			return i18nc("event is happening now", "now")
		} else if (minutes < 60) {
			return i18nc("event starts in %1 minutes", "in %1 min", minutes)
		} else if (minutes < 24 * 60) {
			return i18nc("event starts in %1 hours", "in %1 h", Math.round(minutes / 60))
		}
		return ''
	}

	// Compact (C): each event is a filled, rounded row.
	backgroundColor: agendaStyle === 'compact' ? Qt.alpha(Kirigami.Theme.textColor, 0.05) : "transparent"
	radius: agendaStyle === 'compact' ? Kirigami.Units.cornerRadius * 1.5 : 0
	readonly property int rowPadding: agendaStyle === 'compact' ? Math.round(Kirigami.Units.smallSpacing * 1.5) : 0


	//---


	QQC2.ToolTip {
		id: eventToolTip
		x: 0
		y: agendaEventItem.height + Kirigami.Units.smallSpacing
		width: agendaEventItem.width
		delay: 1000

		contentItem: Loader {
			active: eventToolTip.visible
			sourceComponent: GridLayout {
				columns: 2

				EventPropertyIcon {
					visible: toolTipDescriptionLabel.showProperty
					source: "x-shape-text"
					Layout.fillHeight: false
					Layout.alignment: Qt.AlignTop
				}
				Text {
					id: toolTipDescriptionLabel
					readonly property bool showProperty: eventDescription.showInTooltip && text
					visible: showProperty
					text: Shared.renderText(model.description)
					color: eventToolTip.palette.text
					font: eventToolTip.font
					wrapMode: Text.Wrap
					Layout.fillWidth: true
				}

				EventPropertyIcon {
					source: "view-calendar-day"
				}
				Text {
					text: {
						var event = events.get(eventItemIndex)
						var calendar = eventModel.getCalendar(event.calendarId)
						return calendar.summary
					}
					color: eventToolTip.palette.text
					font: eventToolTip.font
					wrapMode: Text.Wrap
					Layout.fillWidth: true
				}
			}
		}
	}


	//---
	RowLayout {
		id: contents
		anchors.left: parent.left
		anchors.right: parent.right
		anchors.top: parent.top
		anchors.margins: agendaEventItem.rowPadding
		anchors.leftMargin: agendaEventItem.rowPadding * 2
		anchors.rightMargin: agendaEventItem.rowPadding * 2
		spacing: agendaEventItem.agendaStyle === 'plasma' ? Kirigami.Units.largeSpacing : Kirigami.Units.largeSpacing
		// B dims events that have ended.
		opacity: agendaEventItem.agendaStyle === 'plasma' && agendaEventItem.isPast && !eventItemInProgress ? 0.55 : 1

		// B: the start time (or "All day") in its own column.
		PlasmaComponents3.Label {
			visible: agendaEventItem.agendaStyle === 'plasma' && !editEventForm.visible
			Layout.preferredWidth: appletConfig.agendaTimeColumnWidth
			Layout.alignment: Qt.AlignTop
			Layout.topMargin: 2
			horizontalAlignment: Text.AlignRight
			text: agendaEventItem.startTimeText
			color: eventItemInProgress ? inProgressColor : Kirigami.Theme.textColor
			opacity: eventItemInProgress ? 1 : 0.65
			font: Kirigami.Theme.smallFont
			elide: Text.ElideRight
		}

		// B: a rounded colour bar.
		Rectangle {
			visible: agendaEventItem.agendaStyle === 'plasma'
			implicitWidth: appletConfig.eventIndicatorWidth
			Layout.fillHeight: true
			radius: width / 2
			color: model.backgroundColor || Kirigami.Theme.textColor
		}

		// A and C: a colour dot.
		Rectangle {
			visible: agendaEventItem.agendaStyle !== 'plasma'
			implicitWidth: Math.round(Kirigami.Units.gridUnit * 0.55)
			implicitHeight: implicitWidth
			radius: width / 2
			Layout.alignment: agendaEventItem.agendaStyle === 'today' ? Qt.AlignTop : Qt.AlignVCenter
			Layout.topMargin: agendaEventItem.agendaStyle === 'today' ? Math.round(eventSummary.implicitHeight / 2 - implicitHeight / 2) : 0
			color: model.backgroundColor || Kirigami.Theme.textColor
		}

		ColumnLayout {
			id: eventColumn
			Layout.fillWidth: true
			spacing: 0

			PlasmaComponents3.Label {
				id: eventSummary
				text: {
					if (isCondensed && model.location) {
						return model.summary + " | " + model.location
					} else {
						return model.summary
					}
				}
				color: eventItemInProgress ? inProgressColor : Kirigami.Theme.textColor
				font.pointSize: -1
				font.pixelSize: appletConfig.agendaFontSize
				font.weight: eventItemInProgress ? inProgressFontWeight : Font.Normal
				visible: !editEventForm.visible
				Layout.fillWidth: true
				maximumLineCount: agendaEventItem.agendaStyle === 'compact' ? 1 : undefined
				elide: Text.ElideRight

				// The Following doesn't seem to be applicable anymore (left comment just in case).
				// Wrapping causes reflow, which causes scroll to selection to miss the selected date
				// since it reflows after updateUI/scrollToDate is done.
				wrapMode: Text.Wrap
			}

			PlasmaComponents3.Label {
				id: eventDateTime
				text: {
					if (agendaEventItem.agendaStyle === 'today') {
						// A: the time range, plus the call service ("2:00 – 3:00 PM · Google Meet").
						var range = agendaEventItem.isAllDayEvent || !model.startDateTime || !model.endDateTime
							? i18n("All day")
							: LocaleFuncs.formatEventTime(model.startDateTime, { clock24h: appletConfig.clock24h })
								+ " – " + LocaleFuncs.formatEventTime(model.endDateTime, { clock24h: appletConfig.clock24h })
						return agendaEventItem.conferenceName ? range + " · " + agendaEventItem.conferenceName : range
					}
					if (agendaEventItem.agendaStyle === 'plasma' && agendaEventItem.conferenceName) {
						// B: "Google Meet · Go over the Q1 roadmap"
						var desc = Shared.renderText(model.description || '').replace(/<[^>]*>/g, '').split('\n')[0]
						return desc ? agendaEventItem.conferenceName + " · " + desc : agendaEventItem.conferenceName
					}
					if (appletConfig.modernAgenda) {
						// The time is already in the time column: show how long it is, or for an
						// all-day event which calendar it's from, plus the location.
						var parts = []
						if (isAllDayEvent || !model.startDateTime || !model.endDateTime) {
							if (model.startDateTime && model.endDateTime) {
								var days = Math.round((model.endDateTime - model.startDateTime) / 86400000)
								if (days > 1) {
									parts.push(i18np("%1 day", "%1 days", days))
								}
							}
							var calendar = eventModel.getCalendar(model.calendarId)
							if (calendar && calendar.summary) {
								parts.push(calendar.summary)
							}
						} else {
							parts.push(LocaleFuncs.formatDurationLong((model.endDateTime - model.startDateTime) / 60000))
						}
						if (model.location) {
							parts.push(model.location)
						}
						return parts.join(" · ")
					}
					if (model.location) {
						return eventTimestamp + " | " + model.location
					} else {
						return eventTimestamp
					}
				}
				color: eventItemInProgress ? inProgressColor : Kirigami.Theme.textColor
				opacity: eventItemInProgress ? 1 : 0.65
				font: Kirigami.Theme.smallFont
				Layout.fillWidth: true
				elide: Text.ElideRight
				visible: !editEventForm.visible && !isCondensed && text && agendaEventItem.agendaStyle !== 'compact'
			}

			Item {
				id: eventDescriptionSpacing
				visible: eventDescription.visible
				implicitHeight: 4 * Screen.devicePixelRatio
			}

			PlasmaComponents3.Label {
				id: eventDescription
				readonly property bool showProperty: plasmoid.configuration.agendaShowEventDescription && text
				// B shows descriptions (a call's goes on the detail line above); A and C don't.
				visible: showProperty && !editEventForm.visible && agendaEventItem.agendaStyle === 'plasma' && !agendaEventItem.conferenceName
				text: Shared.renderText(model.description)
				color: Kirigami.Theme.textColor
				opacity: 0.75
				font.pointSize: -1
				font.pixelSize: appletConfig.agendaFontSize
				Layout.fillWidth: true
				wrapMode: Text.Wrap // See warning at eventSummary.wrapMode

				readonly property bool showInTooltip: !showProperty || truncated
				maximumLineCount: plasmoid.configuration.agendaMaxDescriptionLines
				elide: Text.ElideRight

				linkColor: Kirigami.Theme.highlightColor
				onLinkActivated: function(link) { Qt.openUrlExternally(link) }
				MouseArea {
					anchors.fill: parent
					acceptedButtons: Qt.NoButton // we don't want to eat clicks on the Text
					cursorShape: parent.hoveredLink ? Qt.PointingHandCursor : Qt.ArrowCursor
				}
			}

			Item {
				id: eventEditorSpacing
				visible: editEventForm.visible
				implicitHeight: 4 * Screen.devicePixelRatio
			}

			EditEventForm {
				id: editEventForm
				// active: true
			}

			Item {
				id: eventEditorSpacingBelow
				visible: editEventForm.visible
				implicitHeight: 4 * Screen.devicePixelRatio
			}

			Loader {
				id: eventHangoutLinkLoader
				readonly property bool showProperty: plasmoid.configuration.agendaShowEventHangoutLink && !!externalLink
				readonly property string externalLink: model.hangoutLink || model.conferenceData && model.conferenceData.entryPoints && model.conferenceData.entryPoints[0].uri || ''
				// The redesigned rows put their call button at the right (see below).
				visible: showProperty && !editEventForm.visible && !appletConfig.modernAgenda
				active: visible

				sourceComponent: PlasmaComponents3.ToolButton {
					id: eventHangoutLink
					text: {
						if (!!model.conferenceData
							&& !!model.conferenceData.conferenceSolution
							&& !!model.conferenceData.conferenceSolution.name
						) {
							return model.conferenceData.conferenceSolution.name
						} else {
							return i18n("Video call")
						}
					}
					icon.name: "camera-video"
					onClicked: Qt.openUrlExternally(externalLink)
				}
			}

		} // eventColumn

		// A: "in 25 min" on the next event.
		Rectangle {
			visible: agendaEventItem.startsInText !== '' && !editEventForm.visible
			Layout.alignment: Qt.AlignTop
			radius: height / 2
			color: Kirigami.Theme.highlightColor
			implicitHeight: startsInLabel.implicitHeight + 2
			implicitWidth: startsInLabel.implicitWidth + Kirigami.Units.largeSpacing
			PlasmaComponents3.Label {
				id: startsInLabel
				anchors.centerIn: parent
				text: agendaEventItem.startsInText
				font.weight: Font.Bold
				font.pixelSize: Kirigami.Theme.smallFont.pixelSize
				color: Kirigami.Theme.highlightedTextColor
			}
		}

		// A: a "Join" button for video calls; B: just the camera icon.
		PlasmaComponents3.Button {
			visible: agendaEventItem.agendaStyle === 'today' && !!agendaEventItem.externalLink && plasmoid.configuration.agendaShowEventHangoutLink && !editEventForm.visible
			Layout.alignment: Qt.AlignVCenter
			icon.name: "camera-video"
			text: i18nc("join a video call", "Join")
			onClicked: Qt.openUrlExternally(agendaEventItem.externalLink)
		}
		PlasmaComponents3.ToolButton {
			visible: agendaEventItem.agendaStyle === 'plasma' && !!agendaEventItem.externalLink && plasmoid.configuration.agendaShowEventHangoutLink && !editEventForm.visible
			Layout.alignment: Qt.AlignVCenter
			icon.name: "camera-video"
			display: PlasmaComponents3.AbstractButton.IconOnly
			text: i18n("Join %1", agendaEventItem.conferenceName)
			onClicked: Qt.openUrlExternally(agendaEventItem.externalLink)
			PlasmaComponents3.ToolTip.text: text
			PlasmaComponents3.ToolTip.visible: hovered
			PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
		}

		// C: the start time at the right.
		PlasmaComponents3.Label {
			visible: agendaEventItem.agendaStyle === 'compact' && !editEventForm.visible
			Layout.alignment: Qt.AlignVCenter
			text: agendaEventItem.startTimeText
			font: Kirigami.Theme.smallFont
			opacity: 0.65
		}
	}
	
	onLeftClicked: {
		// logger.log('agendaItem.event.leftClicked', model.startDateTime, mouse)
		if (false) {
			var event = events.get(eventItemIndex)
			logger.debugJSON("event", event)
			var calendar = eventModel.getCalendar(event.calendarId)
			logger.debugJSON("calendar", calendar)
			upcomingEvents.sendEventStartingNotification(model)
		} else {
			// agenda_event_clicked == "browser_viewevent"
			if (model.htmlLink) {
				Qt.openUrlExternally(model.htmlLink)
			}
		}
	}

	onLoadContextMenu: {
		var menuItem
		var event = events.get(eventItemIndex)

		menuItem = contextMenu.newMenuItem()
		menuItem.text = i18n("Edit")
		menuItem.icon.name = "edit-rename"
		menuItem.enabled = event.canEdit
		menuItem.triggered.connect(function() {
			editEventForm.active = !editEventForm.active
			agendaScrollView.positionViewAtEvent(agendaItemIndex, eventItemIndex)
		})
		contextMenu.addMenuItem(menuItem)

		var deleteMenuItem = contextMenu.newSubMenu()
		deleteMenuItem.text = i18n("Delete Event")
		deleteMenuItem.menuIcon = "delete"
		menuItem = contextMenu.newMenuItem(deleteMenuItem)
		menuItem.text = i18n("Confirm Deletion")
		menuItem.icon.name = "delete"
		menuItem.enabled = event.canEdit
		menuItem.triggered.connect(function() {
			logger.debug('eventModel.deleteEvent', event.calendarId, event.id)
			eventModel.deleteEvent(event.calendarId, event.id)
		})
		deleteMenuItem.enabled = event.canEdit
		deleteMenuItem.subMenu.addMenuItem(menuItem)
		contextMenu.addMenuItem(deleteMenuItem)

		menuItem = contextMenu.newMenuItem()
		menuItem.text = i18n("Edit in browser")
		menuItem.icon.name = "internet-web-browser"
		menuItem.enabled = !!event.htmlLink
		menuItem.triggered.connect(function() {
			Qt.openUrlExternally(event.htmlLink)
		})
		contextMenu.addMenuItem(menuItem)
	}
}
