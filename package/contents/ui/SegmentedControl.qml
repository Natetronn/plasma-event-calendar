import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// The pill-shaped switch between a few pages, as in the Compact layout's header.
Rectangle {
	id: control

	// [{ label: "..." }, ...]
	property var model: []
	property int currentIndex: 0

	implicitHeight: segments.implicitHeight + 6
	radius: Kirigami.Units.cornerRadius * 1.5
	color: Qt.darker(Kirigami.Theme.backgroundColor, 1.12)
	border.width: 1
	border.color: Qt.alpha(Kirigami.Theme.textColor, 0.08)

	RowLayout {
		id: segments
		anchors.fill: parent
		anchors.margins: 3
		spacing: 2

		Repeater {
			model: control.model
			delegate: PlasmaComponents3.AbstractButton {
				id: segment
				Layout.fillWidth: true
				Layout.preferredWidth: 1
				implicitHeight: Math.round(Kirigami.Units.gridUnit * 1.65)
				readonly property bool selected: control.currentIndex === index
				onClicked: control.currentIndex = index
				Accessible.role: Accessible.PageTab
				Accessible.name: segmentLabel.text

				background: Rectangle {
					radius: Kirigami.Units.cornerRadius
					color: segment.selected ? Qt.alpha(Kirigami.Theme.textColor, 0.1)
						: segment.hovered ? Qt.alpha(Kirigami.Theme.textColor, 0.05) : "transparent"
				}
				contentItem: PlasmaComponents3.Label {
					id: segmentLabel
					text: modelData.label
					horizontalAlignment: Text.AlignHCenter
					verticalAlignment: Text.AlignVCenter
					font.weight: segment.selected ? Font.DemiBold : Font.Normal
					opacity: segment.selected ? 1 : 0.65
				}
			}
		}
	}
}
