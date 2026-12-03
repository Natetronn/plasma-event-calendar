import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

import "LocaleFuncs.js" as LocaleFuncs
import "Shared.js" as Shared

LinkRect {
	id: agendaTaskItem
	readonly property int taskItemIndex: index
	Layout.fillWidth: true
	implicitHeight: contents.implicitHeight + rowPadding * 2

	// The design board this row follows: "plasma" (B), "today" (A) or "compact" (C).
	readonly property string agendaStyle: agendaView.agendaStyle
	// "due today" / "due Nov 30" for the A and C rows.
	readonly property string dueText: {
		if (!model.due || !model.dueDateTime) {
			return ''
		}
		if (Shared.isSameDate(model.dueDateTime, timeModel.currentTime)) {
			return i18nc("task due date", "due today")
		}
		return i18nc("task due date, %1 = date", "due %1", eventTimestamp)
	}
	backgroundColor: agendaStyle === 'compact' ? Qt.alpha(Kirigami.Theme.textColor, 0.05) : "transparent"
	radius: agendaStyle === 'compact' ? Kirigami.Units.cornerRadius * 1.5 : 0
	readonly property int rowPadding: agendaStyle === 'compact' ? Math.round(Kirigami.Units.smallSpacing * 1.5) : 0

	property bool taskIsOverdue: false
	function checkIfIsOverdue() {
		if (model.due) {
			taskIsOverdue = !model.isCompleted && model.dueEndTime < timeModel.currentTime
		} else {
			taskIsOverdue = false
		}
	}
	Connections {
		target: timeModel
		function onLoaded() { agendaTaskItem.checkIfIsOverdue() }
		function onMinuteChanged() { agendaTaskItem.checkIfIsOverdue() }
	}
	Component.onCompleted: {
		agendaTaskItem.checkIfIsOverdue()
	}

	property alias isEditing: editTaskForm.active
	enabled: !isEditing

	readonly property string eventTimestamp: {
		if (model.due) {
			if (model.due.indexOf('T00:00:00.000Z') !== -1) {
				// Due at end of day
				var shortDateFormat = i18nc("short month+date format", "MMM d")
				return Qt.formatDateTime(model.dueDateTime, shortDateFormat)
			} else {
				// Due at specific time
				return LocaleFuncs.formatEventDateTime(model.dueDateTime, {
					clock24h: appletConfig.clock24h,
				})
			}
		} else {
			return ''
		}
	}


	//---
	RowLayout {
		id: contents
		anchors.left: parent.left
		anchors.right: parent.right
		anchors.top: parent.top
		anchors.margins: agendaTaskItem.rowPadding
		anchors.leftMargin: agendaTaskItem.rowPadding * 2
		anchors.rightMargin: agendaTaskItem.rowPadding * 2
		spacing: 4 * Screen.devicePixelRatio

		// Redesigned layouts: the checkbox sits at the right of the time column, so task
		// titles line up with event titles (the extra item stands in for the colour bar).
		Item {
			visible: agendaTaskItem.agendaStyle === 'plasma' && !editTaskForm.visible
			Layout.preferredWidth: appletConfig.agendaTimeColumnWidth - taskCheckBox.implicitWidth
		}

		PlasmaComponents3.CheckBox {
			id: taskCheckBox
			Layout.alignment: Qt.AlignTop
			visible: !editTaskForm.visible
			checked: model.isCompleted

			onToggled: {
				var task = tasks.get(taskItemIndex)
				var args = {
					status: checked ? 'completed' : 'needsAction'
				}
				eventModel.setEventProperties(task.calendarId, task.id, args)
			}
		}

		ColumnLayout {
			id: taskColumn
			Layout.alignment: Qt.AlignTop
			Layout.fillWidth: true
			spacing: 0

			PlasmaComponents3.Label {
				id: taskTitle
				// Google Tasks allows blank titles (eg. the placeholder its "add a task" button
				// creates); show them like untitled events instead of an empty row.
				text: model.title || i18nc("task with no title", "(No title)")
				color: Kirigami.Theme.textColor
				font.strikeout: appletConfig.modernAgenda && model.isCompleted
				opacity: appletConfig.modernAgenda && model.isCompleted ? 0.6 : (model.title ? 1 : 0.6)
				font.pointSize: -1
				font.pixelSize: appletConfig.agendaFontSize
				visible: !editTaskForm.visible
				Layout.fillWidth: true

				// The Following doesn't seem to be applicable anymore (left comment just in case).
				// Wrapping causes reflow, which causes scroll to selection to miss the selected date
				// since it reflows after updateUI/scrollToDate is done.
				wrapMode: Text.Wrap
			}

			// A: "Task · due today" under the title.
			PlasmaComponents3.Label {
				visible: agendaTaskItem.agendaStyle === 'today' && !editTaskForm.visible
				text: agendaTaskItem.dueText ? i18nc("a task, %1 = due date text", "Task · %1", agendaTaskItem.dueText) : i18n("Task")
				color: taskIsOverdue ? isOverdueColor : Kirigami.Theme.textColor
				opacity: taskIsOverdue ? 1 : 0.65
				font: Kirigami.Theme.smallFont
			}

			RowLayout {
				id: taskDue
				readonly property bool showProperty: !!model.due
				visible: showProperty && !editTaskForm.visible && agendaTaskItem.agendaStyle === 'plasma'
				spacing: Kirigami.Units.smallSpacing

				Kirigami.Icon {
					source: "view-task"
					Layout.preferredHeight: taskDueLabel.implicitHeight
					Layout.preferredWidth: taskDueLabel.implicitHeight
				}
				PlasmaComponents3.Label {
					id: taskDueLabel
					text: eventTimestamp
					color: taskIsOverdue ? isOverdueColor : Kirigami.Theme.textColor
					opacity: taskIsOverdue ? 1 : 0.75
					font.pointSize: -1
					font.pixelSize: appletConfig.agendaFontSize
					font.weight: taskIsOverdue ? isOverdueFontWeight : Font.Normal
				}
			}

			Item {
				id: taskNoteSpacing
				visible: taskNotes.visible
				implicitHeight: 4 * Screen.devicePixelRatio
			}

			PlasmaComponents3.Label {
				id: taskNotes
				readonly property bool showProperty: plasmoid.configuration.agendaShowEventDescription && text
				visible: showProperty && !editTaskForm.visible
				text: Shared.renderText(model.notes)
				color: Kirigami.Theme.textColor
				opacity: 0.75
				font.pointSize: -1
				font.pixelSize: appletConfig.agendaFontSize
				Layout.fillWidth: true
				wrapMode: Text.Wrap // See warning at taskTitle.wrapMode

				linkColor: Kirigami.Theme.highlightColor
				onLinkActivated: function(link) { Qt.openUrlExternally(link) }
				MouseArea {
					anchors.fill: parent
					acceptedButtons: Qt.NoButton // we don't want to eat clicks on the Text
					cursorShape: parent.hoveredLink ? Qt.PointingHandCursor : Qt.ArrowCursor
				}
			}

			Item {
				id: taskEditorSpacing
				visible: editTaskForm.visible
				implicitHeight: 4 * Screen.devicePixelRatio
			}

			EditTaskForm {
				id: editTaskForm
				Layout.fillWidth: true
				// active: true
			}

		} // taskColumn

		// C: the due date at the right.
		PlasmaComponents3.Label {
			visible: agendaTaskItem.agendaStyle === 'compact' && !editTaskForm.visible && agendaTaskItem.dueText !== ''
			Layout.alignment: Qt.AlignVCenter
			text: agendaTaskItem.dueText
			color: taskIsOverdue ? isOverdueColor : Kirigami.Theme.textColor
			opacity: taskIsOverdue ? 1 : 0.65
			font: Kirigami.Theme.smallFont
		}

		// PlasmaComponents3.ToolButton {
		// 	id: openInBrowserButton
		// 	Layout.alignment: Qt.AlignTop
		// 	icon.name: "zoom-in" // Breeze icon looks like "open link iocn"
		// 	onClicked: Qt.openUrlExternally(model.htmlLink)
		// }
	}
	
	onLeftClicked: {
		var task = tasks.get(taskItemIndex)
		logger.debugJSON("task", task)
		// var tasklist = eventModel.getTasklist(task.tasklistId)
		// logger.debugJSON("tasklist", tasklist)

		// eventModel.toggleCompleted(event.tasklistId, task.id)
	}

	onLoadContextMenu: {
		var menuItem
		var task = tasks.get(taskItemIndex)

		menuItem = contextMenu.newMenuItem()
		menuItem.text = i18n("Edit")
		menuItem.icon.name = "edit-rename"
		menuItem.enabled = task.canEdit
		menuItem.triggered.connect(function() {
			editTaskForm.active = !editTaskForm.active
			agendaScrollView.positionViewAtTask(agendaItemIndex, taskItemIndex)
		})
		contextMenu.addMenuItem(menuItem)

		var deleteMenuItem = contextMenu.newSubMenu()
		deleteMenuItem.text = i18n("Delete Event")
		deleteMenuItem.menuIcon = "delete"
		menuItem = contextMenu.newMenuItem(deleteMenuItem)
		menuItem.text = i18n("Confirm Deletion")
		menuItem.icon.name = "delete"
		menuItem.enabled = task.canEdit
		menuItem.triggered.connect(function() {
			logger.debug('eventModel.deleteTask', task.calendarId, task.id)
			eventModel.deleteEvent(task.calendarId, task.id)
		})
		// deleteMenuItem.enabled = task.canEdit
		deleteMenuItem.subMenu.addMenuItem(menuItem)
		contextMenu.addMenuItem(deleteMenuItem)

		menuItem = contextMenu.newMenuItem()
		menuItem.text = i18n("Edit in browser")
		menuItem.icon.name = "internet-web-browser"
		menuItem.enabled = !!task.htmlLink
		menuItem.triggered.connect(function() {
			Qt.openUrlExternally(task.htmlLink)
		})
		contextMenu.addMenuItem(menuItem)
	}
}
