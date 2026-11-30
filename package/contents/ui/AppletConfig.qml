import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore

import "lib"
import "lib/ColorUtil.js" as ColorUtil

// Kirigami.Theme is an attached property resolved by walking the visual (Item) parent
// chain, so this can't be a plain QtObject like it was when it only used PlasmaCore's
// "theme" context property.
Item {
	id: config

	property bool showIconOutline: plasmoid.configuration.showOutlines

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
	property color agendaInProgressColor: plasmoid.configuration.agendaInProgressColor || agendaInProgressColorDefault

	property int agendaColumnSpacing: 10 * Screen.devicePixelRatio
	property int agendaDaySpacing: plasmoid.configuration.agendaDaySpacing * Screen.devicePixelRatio
	property int agendaEventSpacing: plasmoid.configuration.agendaEventSpacing * Screen.devicePixelRatio
	property int agendaWeatherColumnWidth: 60 * Screen.devicePixelRatio
	property int agendaWeatherIconSize: plasmoid.configuration.agendaWeatherIconHeight * Screen.devicePixelRatio
	property int agendaDateColumnWidth: 50 * Screen.devicePixelRatio + agendaColumnSpacing * 2
	property int eventIndicatorWidth: (modernAgenda ? 4 : 2) * Screen.devicePixelRatio
	// The redesigned layouts' agenda: day headings above each day, a time column before each event.
	readonly property bool modernAgenda: true // every layout uses the redesigned agenda
	readonly property int agendaTimeColumnWidth: Kirigami.Units.gridUnit * 4

	property int agendaFontSize: plasmoid.configuration.agendaFontSize === 0 ? Kirigami.Theme.defaultFont.pixelSize : plasmoid.configuration.agendaFontSize * Screen.devicePixelRatio

	property int timerClockFontHeight: (modernAgenda ? 30 : 40) * Screen.devicePixelRatio
	property int timerButtonWidth: 48 * Screen.devicePixelRatio


	readonly property string clockFontFamily: plasmoid.configuration.clockFontFamily || Kirigami.Theme.defaultFont.family

	readonly property int lineWeight1: plasmoid.configuration.clockLineBold1 ? Font.Bold : Font.Normal
	readonly property int lineWeight2: plasmoid.configuration.clockLineBold2 ? Font.Bold : Font.Normal

	readonly property string localeTimeFormat: Qt.locale().timeFormat(Locale.ShortFormat)
	readonly property string localeDateFormat: Qt.locale().dateFormat(Locale.ShortFormat)
	readonly property string line1TimeFormat: plasmoid.configuration.clockTimeFormat1 || localeTimeFormat
	readonly property string line2TimeFormat: plasmoid.configuration.clockTimeFormat2 || localeDateFormat
	readonly property string combinedFormat: {
		if (plasmoid.configuration.clockShowLine2) {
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
