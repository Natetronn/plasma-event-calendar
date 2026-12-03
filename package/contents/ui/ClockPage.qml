import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// The Compact layout's clock tab: the timer (with more timers under it) and the alarms.
ColumnLayout {
	id: page
	spacing: Kirigami.Units.largeSpacing

	// 0 = Timers, 1 = Alarms; the popup's footer button follows it.
	readonly property int currentIndex: switcher.currentIndex
	function addNew() {
		if (switcher.currentIndex === 0) {
			timerList.openForm()
		} else {
			alarmsView.openForm()
		}
	}

	SegmentedControl {
		id: switcher
		Layout.alignment: Qt.AlignHCenter
		Layout.preferredWidth: Math.round(Kirigami.Units.gridUnit * 14)
		model: [
			{ label: i18n("Timers") },
			{ label: i18n("Alarms") },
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
	}
}
