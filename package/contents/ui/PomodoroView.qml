import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// The focus page: which phase it is, the countdown, and how far through the set you are.
ColumnLayout {
	id: view
	spacing: Kirigami.Units.largeSpacing

	// Smaller type in a short panel, so nothing runs out of the frame. A fixed choice rather than
	// one worked out from the page's height, which made the layout recalculate in a loop.
	property bool compact: false
	Layout.minimumHeight: 0
	readonly property real fit: compact ? 0.62 : 1

	readonly property color phaseColor: pomodoroModel.phase === 'focus' ? Kirigami.Theme.highlightColor : Kirigami.Theme.positiveTextColor

	// fillWidth too: without one child that can grow, the column stops at its widest child
	Item { Layout.fillWidth: true; Layout.fillHeight: true }

	PlasmaComponents3.Label {
		Layout.alignment: Qt.AlignHCenter
		text: pomodoroModel.phaseName(pomodoroModel.phase)
		color: view.phaseColor
		font.pixelSize: Math.round(Kirigami.Theme.defaultFont.pixelSize * 1.3)
		font.weight: Font.DemiBold
	}

	PlasmaComponents3.Label {
		Layout.alignment: Qt.AlignHCenter
		text: timerModel.formatTimer(pomodoroModel.secondsLeft)
		font.pixelSize: Math.round(Kirigami.Theme.defaultFont.pixelSize * 4 * view.fit)
		font.features: { "tnum": 1 }
		opacity: pomodoroModel.state === 'paused' ? 0.55 : 1
	}

	// One dot per focus session in the set; the filled ones are done.
	Row {
		Layout.alignment: Qt.AlignHCenter
		spacing: Kirigami.Units.smallSpacing
		Repeater {
			model: pomodoroModel.sessionsBeforeLong
			Rectangle {
				width: Kirigami.Units.gridUnit * 0.7
				height: width
				radius: width / 2
				color: index < pomodoroModel.cycleIndex ? view.phaseColor : "transparent"
				border.width: 1
				border.color: index < pomodoroModel.cycleIndex ? view.phaseColor : Qt.alpha(Kirigami.Theme.textColor, 0.4)
			}
		}
	}

	PlasmaComponents3.Label {
		Layout.alignment: Qt.AlignHCenter
		text: i18np("%1 focus session today", "%1 focus sessions today", pomodoroModel.completed)
		font: Kirigami.Theme.smallFont
		opacity: 0.65
	}

	RowLayout {
		Layout.alignment: Qt.AlignHCenter
		Layout.topMargin: Math.round(Kirigami.Units.largeSpacing * view.fit)
		spacing: Kirigami.Units.smallSpacing

		PlasmaComponents3.Button {
			icon.name: pomodoroModel.running ? "media-playback-pause" : "media-playback-start"
			text: pomodoroModel.running ? i18n("Pause") : pomodoroModel.state === 'paused' ? i18n("Resume") : i18n("Start")
			onClicked: pomodoroModel.toggle()
		}
		PlasmaComponents3.Button {
			icon.name: "media-skip-forward"
			text: i18n("Skip")
			onClicked: pomodoroModel.skip()
			PlasmaComponents3.ToolTip.text: i18n("Go to the next phase without finishing this one")
			PlasmaComponents3.ToolTip.visible: hovered
			PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
		}
		PlasmaComponents3.Button {
			icon.name: "view-refresh"
			text: i18n("Reset")
			onClicked: pomodoroModel.reset()
			PlasmaComponents3.ToolTip.text: i18n("Back to a fresh focus session")
			PlasmaComponents3.ToolTip.visible: hovered
			PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
		}
	}

	// fillWidth too: without one child that can grow, the column stops at its widest child
	Item { Layout.fillWidth: true; Layout.fillHeight: true }
}
