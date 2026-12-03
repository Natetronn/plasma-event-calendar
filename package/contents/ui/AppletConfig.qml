import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

import "lib"
import "lib/ColorUtil.js" as ColorUtil

// Kirigami.Theme is an attached property resolved by walking the visual (Item) parent
// chain, so this can't be a plain QtObject like it was when it only used PlasmaCore's
// "theme" context property.
Item {
	id: config

	property bool showIconOutline: Plasmoid.configuration.showOutlines

	property color alternateBackgroundColor: {
		var textColor = Kirigami.Theme.textColor
		var bgColor = Kirigami.Theme.alternateBackgroundColor
		if (ColorUtil.hasEnoughContrast(textColor, bgColor)) {
			return bgColor
		} else {
			// 10% of Text color should be a large enough contrast
			return ColorUtil.setAlpha(textColor, 0.1)
		}
	}



	property color agendaHoverBackground: alternateBackgroundColor
	property color agendaInProgressColorDefault: Kirigami.Theme.highlightColor
	property color agendaInProgressColor: Plasmoid.configuration.agendaInProgressColor || agendaInProgressColorDefault

	property int agendaColumnSpacing: 10
	property int agendaDaySpacing: Plasmoid.configuration.agendaDaySpacing
	property int agendaEventSpacing: Plasmoid.configuration.agendaEventSpacing
	property int agendaWeatherColumnWidth: 60
	property int agendaDateColumnWidth: 50 + agendaColumnSpacing * 2
	property int eventIndicatorWidth: 4
	// The agenda: day headings above each day, a time column before each event.
	readonly property int agendaTimeColumnWidth: Kirigami.Units.gridUnit * 4

	property int agendaFontSize: Plasmoid.configuration.agendaFontSize === 0 ? Kirigami.Theme.defaultFont.pixelSize : Plasmoid.configuration.agendaFontSize

	property int timerClockFontHeight: 30
	property int timerButtonWidth: 48


	readonly property string clockFontFamily: Plasmoid.configuration.clockFontFamily || Kirigami.Theme.defaultFont.family

	readonly property int lineWeight1: Plasmoid.configuration.clockLineBold1 ? Font.Bold : Font.Normal
	readonly property int lineWeight2: Plasmoid.configuration.clockLineBold2 ? Font.Bold : Font.Normal

	readonly property string localeTimeFormat: Qt.locale().timeFormat(Locale.ShortFormat)
	readonly property string localeDateFormat: Qt.locale().dateFormat(Locale.ShortFormat)
	readonly property string line1TimeFormat: Plasmoid.configuration.clockTimeFormat1 || localeTimeFormat
	readonly property string line2TimeFormat: Plasmoid.configuration.clockTimeFormat2 || localeDateFormat
	readonly property string combinedFormat: {
		if (Plasmoid.configuration.clockShowLine2) {
			return line1TimeFormat + '\n' + line2TimeFormat
		} else {
			return line1TimeFormat
		}
	}
	readonly property bool clock24h: {
		var is12hour = combinedFormat.toLowerCase().indexOf('ap') >= 0
		return !is12hour
	}
}
