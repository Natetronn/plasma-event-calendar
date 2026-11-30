import QtQuick
import org.kde.plasma.configuration
import org.kde.plasma.workspace.calendar as PlasmaCalendar

import "../ui/calendars/PlasmaCalendarUtils.js" as PlasmaCalendarUtils

ConfigModel {
	id: configModel

	// Plasma 6: EventPluginsManager is no longer a singleton, so it must be instantiated.
	// Assigned to a property (rather than declared as a bare child) since ConfigModel's
	// default property only accepts ConfigCategory items.
	property var eventPluginsManager: PlasmaCalendar.EventPluginsManager {}

	ConfigCategory {
		name: i18n("General")
		icon: "preferences-system-time"
		source: "config/ConfigGeneral.qml"
	}
	// ConfigCategory {
	// 	name: i18n("Clock")
	// 	icon: "clock"
	// 	source: "config/ConfigClock.qml"
	// }
	ConfigCategory {
		name: i18n("Layout")
		icon: "preferences-desktop-plasma"
		source: "config/ConfigLayout.qml"
	}
	ConfigCategory {
		name: i18n("Timezones")
		icon: "preferences-desktop-locale"
		source: "config/ConfigTimezones.qml"
	}
	ConfigCategory {
		name: i18n("Calendar")
		icon: "office-calendar"
		source: "config/ConfigCalendar.qml"
	}
	ConfigCategory {
		name: i18n("Agenda")
		icon: "preferences-desktop-menu-edit"
		source: "config/ConfigAgenda.qml"
	}
	ConfigCategory {
		name: i18n("Events")
		icon: "preferences-desktop-notification-bell"
		source: "config/ConfigEvents.qml"
	}
	ConfigCategory {
		name: i18n("Google Calendar")
		icon: Qt.resolvedUrl("../icons/google_calendar_96px.png")
		source: "config/ConfigGoogleCalendar.qml"
	}
	ConfigCategory {
		name: i18n("Weather")
		icon: "weather-few-clouds"
		source: "config/ConfigWeather.qml"
	}
	ConfigCategory {
		name: i18n("Advanced")
		icon: "applications-development"
		source: "lib/ConfigAdvanced.qml"
		visible: plasmoid.configuration.debugging
	}

	property Instantiator __eventPlugins: Instantiator {
		model: eventPluginsManager.model
		delegate: ConfigCategory {
			name: model.display
			icon: model.decoration
			source: model.configUi
			readonly property string pluginFilename: PlasmaCalendarUtils.pluginIdToFilename(model.pluginId)
			visible: plasmoid.configuration.enabledCalendarPlugins.indexOf(pluginFilename) > -1
		}

		onObjectAdded: function(index, object) { configModel.appendCategory(object) }
		onObjectRemoved: function(index, object) { configModel.removeCategory(object) }
	}
}
