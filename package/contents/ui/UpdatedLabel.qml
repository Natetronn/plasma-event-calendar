import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// "Updated 2 min ago": when events were last fetched (logic.lastUpdated), for popup footers.
PlasmaComponents3.Label {
	id: label

	property var minuteTick: timeModel.currentTime // re-evaluate as time passes

	text: {
		minuteTick // dependency
		if (!logic.lastUpdated) {
			return ""
		}
		var minutes = Math.floor((Date.now() - logic.lastUpdated.getTime()) / 60000)
		if (minutes < 1) {
			return i18nc("events were fetched", "Updated just now")
		} else if (minutes < 60) {
			return i18ncp("events were fetched", "Updated %1 min ago", "Updated %1 min ago", minutes)
		}
		return i18nc("events were fetched at %1", "Updated at %1", Qt.formatTime(logic.lastUpdated, Qt.locale().timeFormat(Locale.ShortFormat)))
	}
	font: Kirigami.Theme.smallFont
	opacity: 0.6
	elide: Text.ElideRight
}
