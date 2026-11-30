import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

// Root of every settings page: Plasma 6's standard scrolling settings page (margins, title),
// with the page's own items stacked in a column. No sideways scrolling: content fits the
// page width and long text wraps.
KCM.SimpleKCM {
	id: page
	default property alias _contentChildren: content.data

	horizontalScrollBarPolicy: QQC2.ScrollBar.AlwaysOff

	// Kept so existing pages still load; the version is shown on the About page instead.
	property bool showAppletVersion: false

	// The page sizes this item to its width; the column inside leaves room on the right for the
	// page's vertical scrollbar, so nothing ends up underneath it.
	Item {
		implicitHeight: content.implicitHeight

		ColumnLayout {
			id: content
			anchors.left: parent.left
			anchors.right: parent.right
			anchors.rightMargin: Kirigami.Units.gridUnit
			spacing: Kirigami.Units.largeSpacing

			Component.onDestruction: {
				while (children.length > 0) {
					children[children.length - 1].parent = page
				}
			}
		}
	}
}
