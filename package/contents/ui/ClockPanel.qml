import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// The Clock page (Timers / Alarms / Focus) for the layouts that open it from a Timer button,
// with the page's action (Add timer, New alarm, Start focus) in a row underneath.
ColumnLayout {
	id: panel
	spacing: Kirigami.Units.smallSpacing

	ClockPage {
		id: page
		Layout.fillWidth: true
		Layout.fillHeight: true
	}

	RowLayout {
		Layout.fillWidth: true

		Item {
			Layout.fillWidth: true
		}
		PlasmaComponents3.Button {
			icon.name: page.footerIcon
			text: page.footerText
			onClicked: page.footerAction()
		}
	}
}
