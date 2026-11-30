import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// A group of related settings. No frame (Plasma 6 settings don't box their sections); the
// spacing between groups and the HeaderText above them do the grouping. An optional title
// shows as a small heading.
ColumnLayout {
	id: configSection
	Layout.fillWidth: true
	spacing: Kirigami.Units.smallSpacing

	property string title: ""

	Kirigami.Heading {
		visible: configSection.title !== ""
		text: configSection.title
		level: 4
		Layout.fillWidth: true
	}
}
