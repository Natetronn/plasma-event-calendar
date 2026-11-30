import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// A section heading on a settings page.
Kirigami.Heading {
	id: heading
	text: "Heading"
	level: 3
	Layout.fillWidth: true
	Layout.topMargin: Kirigami.Units.largeSpacing
	wrapMode: Text.Wrap
}
