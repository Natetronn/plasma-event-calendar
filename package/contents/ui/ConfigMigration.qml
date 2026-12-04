import QtQuick
import org.kde.plasma.plasmoid

import "./calendars/PlasmaCalendarUtils.js" as PlasmaCalendarUtils
import "./lib/Requests.js" as Requests

QtObject {
	signal migrate()

	function copy(oldKey, newKey) {
		if (typeof Plasmoid.configuration[oldKey] === 'undefined') return
		if (typeof Plasmoid.configuration[newKey] === 'undefined') return
		if (Plasmoid.configuration[oldKey] === Plasmoid.configuration[newKey]) return
		Plasmoid.configuration[newKey] = Plasmoid.configuration[oldKey]
		console.log('[eventcalendar:migrate] copy ' + oldKey + ' => ' + newKey + ' (value: ' + Plasmoid.configuration[oldKey] + ')')
	}

	Component.onCompleted: migrate()
	onMigrate: {
		// Changed in: v1.2.0. The Google login used to be stored in this widget's config file
		// (readable by every user on the machine); it now lives in the system keyring and asks
		// for narrower scopes. An old login can't be moved without passing it through a command
		// line, and the new scopes need a new login anyway: revoke the old one at Google (best
		// effort, so its broader access doesn't linger), clear it, and ask for a new login.
		// Checked on every start rather than once, so a value an older version writes back is
		// cleared again.
		if (Plasmoid.configuration.refreshToken
			|| Plasmoid.configuration.accessToken
			|| Plasmoid.configuration.sessionClientSecret
		) {
			var oldRefreshToken = Plasmoid.configuration.refreshToken
			if (oldRefreshToken) {
				Requests.post({
					url: 'https://oauth2.googleapis.com/revoke',
					data: { token: oldRefreshToken },
				}, function(err, data, xhr) {
					console.log('[eventcalendar:migrate] revoked the old Google login: ' + (err ? 'failed (' + err + ')' : 'ok'))
				})
				Plasmoid.configuration.googleRelogNeeded = true
			}
			Plasmoid.configuration.refreshToken = ''
			Plasmoid.configuration.accessToken = ''
			Plasmoid.configuration.accessTokenType = ''
			Plasmoid.configuration.accessTokenExpiresAt = 0
			Plasmoid.configuration.sessionClientSecret = ''
			Plasmoid.configuration.googleLoggedIn = false
			console.log('[eventcalendar:migrate] removed the Google login from the config file')
		}

		// Modified in: v72
		if (!Plasmoid.configuration.v72Migration) {
			var oldValue = Plasmoid.configuration.enabledCalendarPlugins
			var newValue = PlasmaCalendarUtils.pluginPathToFilenameList(Plasmoid.configuration.enabledCalendarPlugins)
			Plasmoid.configuration.enabledCalendarPlugins = newValue
			console.log('[eventcalendar:migrate] convert enabledCalendarPlugins (' + oldValue + ' => ' + newValue + ')')

			Plasmoid.configuration.v72Migration = true
		}

		// Renamed in: v71
		if (!Plasmoid.configuration.v71Migration) {
			copy('widget_show_meteogram', 'widgetShowMeteogram')
			copy('widget_show_timer', 'widgetShowTimer')
			copy('timer_sfx_enabled', 'timerSfxEnabled')
			copy('timer_sfx_filepath', 'timerSfxFilepath')
			copy('timer_repeats', 'timerRepeats')
			copy('clock_fontfamily', 'clockFontFamily')
			copy('clock_timeformat', 'clockTimeFormat1')
			copy('clock_timeformat_2', 'clockTimeFormat2')
			copy('clock_line_2', 'clockShowLine2')
			copy('clock_line_2_height_ratio', 'clockLine2HeightRatio')
			copy('clock_line_1_bold', 'clockLineBold1')
			copy('clock_line_2_bold', 'clockLineBold2')
			copy('clock_maxheight', 'clockMaxHeight')
			copy('clock_mousewheel_up', 'clockMouseWheelUp')
			copy('clock_mousewheel_down', 'clockMouseWheelDown')
			copy('show_outlines', 'showOutlines')

			copy('agenda_newevent_remember_calendar', 'agendaNewEventRememberCalendar')
			copy('agenda_newevent_last_calendar_id', 'agendaNewEventLastCalendarId')
			copy('agenda_breakup_multiday_events', 'agendaBreakupMultiDayEvents')
			copy('agenda_inProgressColor', 'agendaInProgressColor')
			copy('agenda_fontSize', 'agendaFontSize')

			copy('events_pollinterval', 'eventsPollInterval')

			copy('weather_app_id', 'openWeatherMapAppId')
			copy('weather_city_id', 'openWeatherMapCityId')
			copy('weather_canada_city_id', 'weatherCanadaCityId')
			copy('weather_service', 'weatherService')
			copy('weather_units', 'weatherUnits')

			Plasmoid.configuration.v71Migration = true
		}
	}

}

