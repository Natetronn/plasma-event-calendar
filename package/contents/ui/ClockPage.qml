import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// The Compact layout's clock tab: the timer (with more timers under it) and the alarms.
ColumnLayout {
	id: page
	spacing: Kirigami.Units.largeSpacing

	// In a short panel (Plasma Native, Today First) the Focus page uses smaller type.
	property bool compact: false

	// 0 = Timers, 1 = Alarms, 2 = Focus; the popup's footer button follows the page.
	readonly property int currentIndex: switcher.currentIndex
	readonly property string footerText: currentIndex === 0 ? i18n("Add timer")
		: currentIndex === 1 ? i18n("New alarm")
		: pomodoroModel.running ? i18n("Pause") : i18n("Start focus")
	readonly property string footerIcon: currentIndex === 2
		? (pomodoroModel.running ? "media-playback-pause" : "media-playback-start") : "list-add"
	function footerAction() {
		if (currentIndex === 0) {
			timerList.openForm()
		} else if (currentIndex === 1) {
			alarmsView.openForm()
		} else {
			pomodoroModel.toggle()
		}
	}

	SegmentedControl {
		id: switcher
		Layout.alignment: Qt.AlignHCenter
		Layout.preferredWidth: Math.round(Kirigami.Units.gridUnit * 18)
		model: [
			{ label: i18n("Timers") },
			{ label: i18n("Alarms") },
			{ label: i18n("Focus") },
		]
	}

	StackLayout {
		Layout.fillWidth: true
		Layout.fillHeight: true
		currentIndex: switcher.currentIndex

		// Timers: the main one, centred while it's alone, with the others under it.
		Flickable {
			id: timersFlick
			clip: true
			contentWidth: width
			contentHeight: Math.max(height, timersColumn.implicitHeight)
			boundsBehavior: Flickable.StopAtBounds

			ColumnLayout {
				id: timersColumn
				width: timersFlick.width
				height: timersFlick.contentHeight
				spacing: Kirigami.Units.largeSpacing

				Item {
					Layout.fillHeight: true
				}
				TimerView {
					centered: true
					Layout.fillWidth: true
				}
				TimerListView {
					id: timerList
					Layout.fillWidth: true
				}
				Item {
					Layout.fillHeight: true
				}
			}
		}

		Flickable {
			id: alarmsFlick
			clip: true
			contentWidth: width
			contentHeight: Math.max(height, alarmsView.implicitHeight)
			boundsBehavior: Flickable.StopAtBounds

			AlarmsView {
				id: alarmsView
				width: alarmsFlick.width
			}
		}

		PomodoroView {
			Layout.fillWidth: true
			Layout.fillHeight: true
			compact: page.compact
		}
	}
}
