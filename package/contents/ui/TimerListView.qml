import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// The extra timers under the main one: a row each (label, countdown, start/pause, +1 minute,
// reset, delete) and a small form for adding another.
ColumnLayout {
	id: view
	spacing: Kirigami.Units.smallSpacing

	property bool adding: false

	PlasmaComponents3.Label {
		visible: timerListModel.timers.length > 0
		Layout.topMargin: Kirigami.Units.largeSpacing
		text: i18n("Other timers")
		font: Kirigami.Theme.smallFont
		opacity: 0.65
	}

	Repeater {
		model: timerListModel.timers

		delegate: Rectangle {
			id: row
			Layout.fillWidth: true
			implicitHeight: rowLayout.implicitHeight + Kirigami.Units.smallSpacing * 2
			radius: Kirigami.Units.cornerRadius * 1.5
			color: Qt.alpha(Kirigami.Theme.textColor, modelData.state === 'done' ? 0.12 : 0.05)

			readonly property bool running: modelData.state === 'running'

			RowLayout {
				id: rowLayout
				anchors.fill: parent
				anchors.leftMargin: Kirigami.Units.largeSpacing
				anchors.rightMargin: Kirigami.Units.smallSpacing
				anchors.topMargin: Kirigami.Units.smallSpacing
				anchors.bottomMargin: Kirigami.Units.smallSpacing
				spacing: Kirigami.Units.smallSpacing

				ColumnLayout {
					Layout.fillWidth: true
					spacing: 0
					PlasmaComponents3.Label {
						Layout.fillWidth: true
						text: modelData.label || timerModel.formatTimer(modelData.duration)
						elide: Text.ElideRight
					}
					PlasmaComponents3.Label {
						text: modelData.state === 'done' ? i18n("Finished")
							: modelData.state === 'paused' ? i18n("Paused")
							: modelData.state === 'idle' ? i18n("Ready")
							: i18n("of %1", timerModel.formatTimer(modelData.duration))
						font: Kirigami.Theme.smallFont
						opacity: 0.65
					}
				}

				PlasmaComponents3.Label {
					text: {
						timerListModel.tickCount // recalculate every second
						return timerModel.formatTimer(timerListModel.secondsLeft(modelData))
					}
					font.pixelSize: Math.round(Kirigami.Theme.defaultFont.pixelSize * 1.6)
					font.features: { "tnum": 1 }
				}

				PlasmaComponents3.ToolButton {
					icon.name: row.running ? "media-playback-pause" : "media-playback-start"
					text: row.running ? i18n("Pause") : i18n("Start")
					display: PlasmaComponents3.AbstractButton.IconOnly
					onClicked: row.running ? timerListModel.pause(modelData.id) : timerListModel.start(modelData.id)
					PlasmaComponents3.ToolTip.text: text
					PlasmaComponents3.ToolTip.visible: hovered
					PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
				}
				PlasmaComponents3.ToolButton {
					icon.name: "list-add"
					text: i18n("Add a minute")
					display: PlasmaComponents3.AbstractButton.IconOnly
					onClicked: timerListModel.addMinute(modelData.id)
					PlasmaComponents3.ToolTip.text: text
					PlasmaComponents3.ToolTip.visible: hovered
					PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
				}
				PlasmaComponents3.ToolButton {
					visible: modelData.state !== 'idle'
					icon.name: "view-refresh"
					text: i18n("Reset")
					display: PlasmaComponents3.AbstractButton.IconOnly
					onClicked: timerListModel.reset(modelData.id)
					PlasmaComponents3.ToolTip.text: text
					PlasmaComponents3.ToolTip.visible: hovered
					PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
				}
				PlasmaComponents3.ToolButton {
					icon.name: "edit-delete"
					text: i18n("Delete")
					display: PlasmaComponents3.AbstractButton.IconOnly
					onClicked: timerListModel.remove(modelData.id)
					PlasmaComponents3.ToolTip.text: text
					PlasmaComponents3.ToolTip.visible: hovered
					PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
				}
			}
		}
	}

	PlasmaComponents3.Button {
		visible: !view.adding
		Layout.alignment: Qt.AlignHCenter
		Layout.topMargin: Kirigami.Units.smallSpacing
		icon.name: "list-add"
		text: i18n("Add another timer")
		onClicked: {
			view.adding = true
			labelField.forceActiveFocus()
		}
	}

	ColumnLayout {
		visible: view.adding
		Layout.fillWidth: true
		spacing: Kirigami.Units.smallSpacing

		PlasmaComponents3.TextField {
			id: labelField
			Layout.fillWidth: true
			placeholderText: i18n("Label (optional), eg. Pasta")
		}
		RowLayout {
			Layout.fillWidth: true
			spacing: Kirigami.Units.smallSpacing

			QQC2.SpinBox {
				id: hoursBox
				from: 0
				to: 99
				editable: true
				textFromValue: function(v) { return i18nc("hours, short", "%1 h", v) }
				valueFromText: function(t) { return parseInt(t) || 0 }
			}
			QQC2.SpinBox {
				id: minutesBox
				from: 0
				to: 59
				value: 5
				editable: true
				textFromValue: function(v) { return i18nc("minutes, short", "%1 min", v) }
				valueFromText: function(t) { return parseInt(t) || 0 }
			}
			QQC2.SpinBox {
				id: secondsBox
				from: 0
				to: 59
				editable: true
				textFromValue: function(v) { return i18nc("seconds, short", "%1 s", v) }
				valueFromText: function(t) { return parseInt(t) || 0 }
			}
			Item { Layout.fillWidth: true }
		}
		RowLayout {
			Layout.fillWidth: true
			Item { Layout.fillWidth: true }
			PlasmaComponents3.Button {
				text: i18n("Cancel")
				onClicked: view.adding = false
			}
			PlasmaComponents3.Button {
				icon.name: "media-playback-start"
				text: i18n("Start")
				enabled: hoursBox.value * 3600 + minutesBox.value * 60 + secondsBox.value > 0
				onClicked: {
					timerListModel.addTimer(hoursBox.value * 3600 + minutesBox.value * 60 + secondsBox.value, labelField.text.trim())
					labelField.text = ''
					view.adding = false
				}
			}
		}
	}
}
