import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.private.digitalclock as DigitalClock
import org.kde.plasma.plasmoid

Item {
	id: tooltipContentItem

	property int preferredTextWidth: Kirigami.Units.gridUnit * 20

	// Size from the layout's implicit size, not childrenRect: childrenRect is still empty
	// when Plasma 6 first measures the tooltip, which showed it as a tiny empty box.
	implicitWidth: columnLayout.implicitWidth + Kirigami.Units.gridUnit
	implicitHeight: columnLayout.implicitHeight + Kirigami.Units.gridUnit

	LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
	LayoutMirroring.childrenInherit: true

	property var dataSource: timeModel.dataSource
	readonly property string timezoneTimeFormat: Qt.locale().timeFormat(Locale.ShortFormat)

	function timeForZone(zone) {
		if (!dataSource.data[zone] || !dataSource.data[zone]["DateTime"]) {
			return ""
		}

		// get the time for the given timezone from the dataengine
		var now = dataSource.data[zone]["DateTime"]
		// get current UTC time
		var msUTC = now.getTime() + (now.getTimezoneOffset() * 60000)
		// add the dataengine TZ offset to it
		var dateTime = new Date(msUTC + (dataSource.data[zone]["Offset"] * 1000))

		// "8:41 PM EET", plus the date when it isn't today there
		var formattedTime = Qt.formatTime(dateTime, timezoneTimeFormat)
		var code = dataSource.data[zone]["Timezone Abbreviation"]
		if (code) {
			formattedTime += " " + code
		}

		if (dateTime.getDay() != dataSource.data["Local"]["DateTime"].getDay()) {
			formattedTime += " (" + Qt.formatDate(dateTime, Locale.ShortFormat) + ")"
		}

		return formattedTime
	}

	function nameForZone(zone) {
		var data = dataSource.data[zone] || {}
		// "Africa/Cairo" -> "Cairo", from the engine's city when it has one, else from the id
		var city = data["Timezone City"] || ('' + zone).split('/').pop().replace(/_/g, ' ')
		return DigitalClock.TimeZonesI18n.i18nCity(city) || city
	}

	ColumnLayout {
		id: columnLayout
		anchors {
			left: parent.left
			top: parent.top
			margins: Kirigami.Units.gridUnit / 2
		}
		spacing: Kirigami.Units.largeSpacing

		RowLayout {
			spacing: Kirigami.Units.largeSpacing

			Kirigami.Icon {
				id: tooltipIcon
				source: "preferences-system-time"
				Layout.alignment: Qt.AlignTop
				visible: true
				implicitWidth: Kirigami.Units.iconSizes.medium
				Layout.preferredWidth: implicitWidth
				Layout.preferredHeight: implicitWidth
			}

			ColumnLayout {
				spacing: 0

				Kirigami.Heading {
					id: tooltipMaintext
					level: 3
					Layout.minimumWidth: Math.min(implicitWidth, preferredTextWidth)
					Layout.maximumWidth: preferredTextWidth
					elide: Text.ElideRight
					text: Qt.formatTime(timeModel.currentTime, Qt.locale().timeFormat(Locale.LongFormat))
				}

				PlasmaComponents3.Label {
					id: tooltipSubtext
					Layout.minimumWidth: Math.min(implicitWidth, preferredTextWidth)
					Layout.maximumWidth: preferredTextWidth
					text: Qt.formatDate(timeModel.currentTime, Qt.locale().dateFormat(Locale.LongFormat))
					opacity: 0.6
				}
			}
		}


		GridLayout {
			id: timezoneLayout
			Layout.minimumWidth: Math.min(implicitWidth, preferredTextWidth)
			Layout.maximumWidth: preferredTextWidth
			// Layout.maximumHeight: childrenRect.height // Causes binding loop
			columns: 2
			visible: timezoneRepeater.count > 0

			Repeater {
				id: timezoneRepeater
				model: {
					// The timezones need to be duplicated in the array
					// because we need their data twice - once for the name
					// and once for the time and the Repeater delegate cannot
					// be one Item with two Labels because that wouldn't work
					// in a grid then
					var timezones = []
					for (var i = 0; i < Plasmoid.configuration.selectedTimeZones.length; i++) {
						var timezone = Plasmoid.configuration.selectedTimeZones[i]
						if (timezone != 'Local') {
							timezones.push(timezone)
							timezones.push(timezone)
						}
					}

					return timezones
				}

				PlasmaComponents3.Label {
					id: timezone
					Layout.alignment: index % 2 === 0 ? Qt.AlignRight : Qt.AlignLeft

					wrapMode: Text.NoWrap
					text: index % 2 == 0 ? nameForZone(modelData) : timeForZone(modelData)
					font.weight: index % 2 == 0 ? Font.Bold : Font.Normal
					elide: Text.ElideNone
					opacity: 0.6
				}
			}
		}
	}
}
