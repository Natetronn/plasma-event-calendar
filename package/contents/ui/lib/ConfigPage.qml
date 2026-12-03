import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.plasmoid

import "Cfg.js" as Cfg

// Root of every settings page: Plasma 6's standard scrolling settings page (margins, title),
// with the page's own items stacked in a column. No sideways scrolling: content fits the
// page width and long text wraps.
KCM.SimpleKCM {
	id: page
	default property alias _contentChildren: content.data

	horizontalScrollBarPolicy: QQC2.ScrollBar.AlwaysOff

	// Plasma's config dialog enables Apply while unsavedChanges is true, calls saveConfig() on
	// Apply / OK and simply drops the page on Cancel. Controls stage their changes here.
	readonly property bool isConfigPage: true
	property var cfgPending: ({})
	property bool unsavedChanges: Object.keys(cfgPending).length > 0

	function cfgGet(key) {
		return key in cfgPending ? cfgPending[key] : Plasmoid.configuration[key]
	}

	function cfgSet(key, value) {
		var pending = Object.assign({}, cfgPending)
		if (Cfg.same(value, Plasmoid.configuration[key])) {
			delete pending[key]
		} else {
			pending[key] = value
		}
		cfgPending = pending
	}

	// Write the staged changes now: Apply, or an action that reads the saved config (login).
	function cfgFlush() {
		for (var key in cfgPending) {
			Plasmoid.configuration[key] = cfgPending[key]
		}
		cfgPending = {}
	}

	function saveConfig() {
		cfgFlush()
	}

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
