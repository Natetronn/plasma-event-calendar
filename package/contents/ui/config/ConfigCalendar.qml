import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

import org.kde.plasma.workspace.calendar as PlasmaCalendar
import org.kde.plasma.plasmoid

import "../lib"
import "../calendars/PlasmaCalendarUtils.js" as PlasmaCalendarUtils

// The month, and where its events come from.
ConfigPage {
	id: page

	// Plasma 6: EventPluginsManager is no longer a singleton, so it must be instantiated.
	PlasmaCalendar.EventPluginsManager {
		id: eventPluginsManager
	}

	HeaderText {
		text: i18n("Month")
	}

	ConfigSection {
		RowLayout {
			QQC2.Label {
				text: i18n("First day of the week:")
			}
			QQC2.ComboBox {
				// [-1, 0, 1, 2, 3, 4, 5, 6] // Default = -1, 0..6 = Sun..Sat
				model: ListModel {}
				textRole: "text"

				Component.onCompleted: {
					model.append({
						text: i18n("Follow my language and region settings"),
						value: -1,
					})
					for (var i = 0; i < 7; i++) {
						model.append({
							text: Qt.locale().dayName(i),
							value: i,
						})
					}

					// The firstDayOfWeek enum starts at -1 instead of 0
					currentIndex = Plasmoid.configuration.firstDayOfWeek + 1
					currentIndexChanged.connect(function(){
						Plasmoid.configuration.firstDayOfWeek = currentIndex - 1
					})
				}
			}
		}

		ConfigRadioButtonGroup {
			id: doubleClickDateGroup
			label: i18n("Double-clicking a day:")
			configKey: 'monthDayDoubleClick'
			model: [
				{ value: 'GoogleCalWeb', text: i18n("Starts a new event in Google Calendar (opens your browser)") },
				{ value: 'DoNothing', text: i18n("Does nothing") },
			]
		}
	}

	HeaderText {
		text: i18n("Calendar sources")
	}

	QQC2.Label {
		Layout.fillWidth: true
		wrapMode: Text.Wrap
		opacity: 0.7
		text: i18n("Google Calendar and Google Tasks are set up on the Google Calendar page. Plasma's own calendar plugins, such as holidays:")
	}

	// From digitalclock's configCalendar.qml
	signal configurationChanged()
	ConfigSection {
		Repeater {
			id: calendarPluginsRepeater
			model: eventPluginsManager.model
			delegate: QQC2.CheckBox {
				text: model.display
				checked: model.checked
				onClicked: {
					model.checked = checked // needed for model's setData to be called
					// page.configurationChanged()
					page.saveConfig()
				}
			}
		}
	}
	function saveConfig() {
		Plasmoid.configuration.enabledCalendarPlugins = PlasmaCalendarUtils.pluginIdListToFilenameList(eventPluginsManager.enabledPlugins)
	}
	Component.onCompleted: {
		PlasmaCalendarUtils.populateEnabledPluginsByFilename(eventPluginsManager, Plasmoid.configuration.enabledCalendarPlugins)
	}
}
