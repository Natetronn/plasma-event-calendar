import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// The Clock page (Timers / Alarms / Focus) for the layouts that open it from a Timer button,
// with the page's action (Add timer, New alarm, Start focus) in a row underneath.
ColumnLayout {
	id: panel
	spacing: Kirigami.Units.smallSpacing

	// Smaller type on the Focus page; false where the panel is tall.
	property bool compact: true

	ClockPage {
		id: page
		compact: panel.compact
		Layout.fillWidth: true
		Layout.fillHeight: true
		// Shrink to the panel instead of pushing the action button out of the frame.
		Layout.minimumHeight: 0
		Layout.preferredHeight: 0
	}

	// The Focus page has its own Start / Pause button.
	RowLayout {
		visible: page.currentIndex !== 2
		Layout.fillWidth: true

		PlasmaComponents3.Button {
			icon.name: page.footerIcon
			text: page.footerText
			onClicked: page.footerAction()
		}
		Item {
			Layout.fillWidth: true
		}
	}
}
