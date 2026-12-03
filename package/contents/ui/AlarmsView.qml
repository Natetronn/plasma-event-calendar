import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.plasmoid

// The alarm list (time, label, repeat days, on/off switch, edit, delete) and the form for a new
// or edited alarm.
ColumnLayout {
	id: view
	spacing: Kirigami.Units.smallSpacing

	property bool adding: false
	property int editingId: -1 // -1 = a new alarm
	property date newTime: new Date()
	property var newDays: []

	function openForm() {
		var t = new Date()
		t.setHours(t.getHours() + 1, 0, 0, 0)
		newTime = t
		newDays = []
		labelField.text = ''
		editingId = -1
		adding = true
	}

	function openEditForm(alarm) {
		var t = new Date()
		t.setHours(alarm.hour, alarm.minute, 0, 0)
		newTime = t
		newDays = alarm.days.slice()
		labelField.text = alarm.label
		editingId = alarm.id
		adding = true
	}

	// The week starts where the month does (Settings > Calendar > First day of the week).
	readonly property int firstDay: Plasmoid.configuration.firstDayOfWeek >= 0 ? Plasmoid.configuration.firstDayOfWeek : Qt.locale().firstDayOfWeek % 7

	PlasmaComponents3.Label {
		visible: alarmModel.alarms.length === 0 && !view.adding
		Layout.fillWidth: true
		Layout.topMargin: Kirigami.Units.gridUnit * 2
		horizontalAlignment: Text.AlignHCenter
		text: i18n("No alarms yet")
		opacity: 0.65
	}

	Repeater {
		model: alarmModel.alarms

		delegate: Rectangle {
			Layout.fillWidth: true
			implicitHeight: alarmRow.implicitHeight + Kirigami.Units.smallSpacing * 2
			radius: Kirigami.Units.cornerRadius * 1.5
			color: Qt.alpha(Kirigami.Theme.textColor, 0.05)

			// Tap the alarm (not its switch or delete button) to change it.
			TapHandler {
				onTapped: view.openEditForm(modelData)
			}
			HoverHandler {
				cursorShape: Qt.PointingHandCursor
			}

			RowLayout {
				id: alarmRow
				anchors.fill: parent
				anchors.leftMargin: Kirigami.Units.largeSpacing
				anchors.rightMargin: Kirigami.Units.smallSpacing
				anchors.topMargin: Kirigami.Units.smallSpacing
				anchors.bottomMargin: Kirigami.Units.smallSpacing
				spacing: Kirigami.Units.largeSpacing
				opacity: modelData.enabled ? 1 : 0.55

				PlasmaComponents3.Label {
					text: alarmModel.timeText(modelData.hour, modelData.minute)
					font.pixelSize: Math.round(Kirigami.Theme.defaultFont.pixelSize * 1.9)
					font.features: { "tnum": 1 }
				}
				ColumnLayout {
					Layout.fillWidth: true
					spacing: 0
					PlasmaComponents3.Label {
						Layout.fillWidth: true
						visible: !!modelData.label
						text: modelData.label
						elide: Text.ElideRight
					}
					PlasmaComponents3.Label {
						Layout.fillWidth: true
						text: alarmModel.repeatText(modelData.days)
						font: Kirigami.Theme.smallFont
						opacity: 0.65
						elide: Text.ElideRight
					}
				}
				PlasmaComponents3.Switch {
					checked: modelData.enabled
					onToggled: alarmModel.setEnabled(modelData.id, checked)
					Accessible.name: i18n("Alarm on")
				}
				PlasmaComponents3.ToolButton {
					icon.name: "document-edit"
					text: i18n("Edit")
					display: PlasmaComponents3.AbstractButton.IconOnly
					onClicked: view.openEditForm(modelData)
					PlasmaComponents3.ToolTip.text: text
					PlasmaComponents3.ToolTip.visible: hovered
					PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
				}
				PlasmaComponents3.ToolButton {
					icon.name: "edit-delete"
					text: i18n("Delete")
					display: PlasmaComponents3.AbstractButton.IconOnly
					onClicked: alarmModel.removeAlarm(modelData.id)
					PlasmaComponents3.ToolTip.text: text
					PlasmaComponents3.ToolTip.visible: hovered
					PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
				}
			}
		}
	}

	ColumnLayout {
		visible: view.adding
		Layout.fillWidth: true
		spacing: Kirigami.Units.smallSpacing

		RowLayout {
			Layout.fillWidth: true
			spacing: Kirigami.Units.smallSpacing
			PlasmaComponents3.Label {
				text: i18n("Time:")
			}
			TimeSelector {
				dateTime: view.newTime
				onDateTimeShifted: function(oldDateTime, deltaDateTime, newDateTime) {
					view.newTime = newDateTime
				}
			}
			Item { Layout.fillWidth: true }
		}

		PlasmaComponents3.TextField {
			id: labelField
			Layout.fillWidth: true
			placeholderText: i18n("Label (optional), eg. Wake up")
		}

		PlasmaComponents3.Label {
			text: i18n("Repeat (none = once):")
			font: Kirigami.Theme.smallFont
			opacity: 0.65
		}
		RowLayout {
			Layout.fillWidth: true
			spacing: 2
			Repeater {
				model: 7
				delegate: PlasmaComponents3.ToolButton {
					readonly property int day: (view.firstDay + index) % 7 // 0 = Sunday
					Layout.fillWidth: true
					Layout.preferredWidth: 1
					checkable: true
					checked: view.newDays.indexOf(day) >= 0
					text: Qt.locale().dayName(day === 0 ? 7 : day, Locale.ShortFormat)
					onToggled: {
						var d = view.newDays.slice()
						var i = d.indexOf(day)
						if (checked && i < 0) {
							d.push(day)
						} else if (!checked && i >= 0) {
							d.splice(i, 1)
						}
						view.newDays = d
					}
				}
			}
		}

		RowLayout {
			Layout.fillWidth: true
			Item { Layout.fillWidth: true }
			PlasmaComponents3.Button {
				text: i18n("Cancel")
				onClicked: view.adding = false
			}
			PlasmaComponents3.Button {
				icon.name: "dialog-ok"
				text: i18n("Save")
				onClicked: {
					if (view.editingId >= 0) {
						alarmModel.updateAlarm(view.editingId, view.newTime.getHours(), view.newTime.getMinutes(), labelField.text.trim(), view.newDays)
					} else {
						alarmModel.addAlarm(view.newTime.getHours(), view.newTime.getMinutes(), labelField.text.trim(), view.newDays)
					}
					view.adding = false
				}
			}
		}
	}
}
