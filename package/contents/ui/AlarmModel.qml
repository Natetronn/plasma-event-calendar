import QtQuick
import org.kde.plasma.plasmoid

import "Shared.js" as Shared

// The alarms: a time of day, an optional label, and the days it repeats on (none = once).
// Stored as JSON in the settings. Checked every few seconds while the widget runs (it lives in
// the panel, so alarms ring with the popup closed); an alarm that came due while Plasma was
// off or the computer asleep rings once when Plasma is back, marked as missed.
QtObject {
	id: alarmModel

	// [{ id, hour, minute, label, days: [0..6, Sunday = 0], enabled }]
	property var alarms: []
	// One-shot snoozes: [{ label, at (ms) }]
	property var snoozed: []
	property real lastCheck: 0

	readonly property int snoozeMinutes: 10
	// How far back to look for alarms that came due while Plasma wasn't running.
	readonly property real maxLookbackMs: 12 * 60 * 60 * 1000

	function load() {
		try {
			var list = JSON.parse(Plasmoid.configuration.alarmsJson || '[]')
			alarms = Array.isArray(list) ? list : []
		} catch (e) {
			alarms = []
		}
		var now = Date.now()
		var saved = Plasmoid.configuration.alarmsLastCheck
		lastCheck = saved > 0 ? Math.max(saved, now - maxLookbackMs) : now
	}

	function save() {
		Plasmoid.configuration.alarmsJson = JSON.stringify(alarms)
	}

	function nextId() {
		var id = 1
		for (var i = 0; i < alarms.length; i++) {
			id = Math.max(id, alarms[i].id + 1)
		}
		return id
	}

	function addAlarm(hour, minute, label, days) {
		var list = alarms.slice()
		list.push({ id: nextId(), hour: hour, minute: minute, label: label || '', days: days || [], enabled: true })
		list.sort(function(a, b) { return (a.hour * 60 + a.minute) - (b.hour * 60 + b.minute) })
		alarms = list
		save()
	}

	// Change an alarm's time, label and days; editing turns it back on.
	function updateAlarm(id, hour, minute, label, days) {
		var list = alarms.map(function(a) {
			if (a.id === id) {
				return { id: id, hour: hour, minute: minute, label: label || '', days: days || [], enabled: true }
			}
			return a
		})
		list.sort(function(a, b) { return (a.hour * 60 + a.minute) - (b.hour * 60 + b.minute) })
		alarms = list
		save()
	}

	function setEnabled(id, enabled) {
		alarms = alarms.map(function(a) {
			if (a.id === id) {
				a.enabled = enabled
			}
			return a
		})
		save()
	}

	function removeAlarm(id) {
		alarms = alarms.filter(function(a) { return a.id !== id })
		save()
	}

	// "Once", "Every day", "Weekdays", "Weekends", or the day names ("Mon, Wed").
	function repeatText(days) {
		if (!days || days.length === 0) {
			return i18n("Once")
		}
		var sorted = days.slice().sort()
		var key = sorted.join(',')
		if (sorted.length === 7) {
			return i18n("Every day")
		}
		if (key === '1,2,3,4,5') {
			return i18n("Weekdays")
		}
		if (key === '0,6') {
			return i18n("Weekends")
		}
		var first = Plasmoid.configuration.firstDayOfWeek >= 0 ? Plasmoid.configuration.firstDayOfWeek : Qt.locale().firstDayOfWeek % 7
		var ordered = []
		for (var i = 0; i < 7; i++) {
			var d = (first + i) % 7
			if (sorted.indexOf(d) >= 0) {
				ordered.push(Qt.locale().dayName(d === 0 ? 7 : d, Locale.ShortFormat))
			}
		}
		return ordered.join(', ')
	}

	function timeText(hour, minute) {
		return Qt.formatTime(new Date(2000, 0, 1, hour, minute), Locale.ShortFormat)
	}

	function ring(label, hour, minute, missed) {
		var args = {
			appName: i18n("Alarm"),
			appIcon: "alarm-symbolic",
			summary: label || i18n("Alarm"),
			body: missed
				? i18n("Missed alarm from %1", timeText(hour, minute))
				: timeText(hour, minute),
			expireTimeout: 0, // stays until you answer it
			actions: [
				'snooze,' + i18np("Snooze %1 minute", "Snooze %1 minutes", snoozeMinutes),
				'dismiss,' + i18n("Dismiss"),
			],
		}
		if (Plasmoid.configuration.alarmSfxEnabled) {
			args.soundFile = Plasmoid.configuration.alarmSfxPath
		}
		try {
			notificationManager.notify(args, function(actionId) {
				if (actionId === 'snooze') {
					var list = snoozed.slice()
					list.push({ label: label, hour: hour, minute: minute, at: Date.now() + snoozeMinutes * 60 * 1000 })
					snoozed = list
				}
			})
		} catch (e) {
			console.log('[eventcalendar] alarm notification failed: ' + e)
		}
	}

	function check() {
		var now = new Date()
		var nowMs = now.getTime()
		var changed = false
		// Move the "last looked" mark first, so a failure while ringing can't make the same
		// alarm ring again on every check.
		var since = lastCheck
		lastCheck = nowMs

		for (var i = 0; i < alarms.length; i++) {
			var a = alarms[i]
			if (!a.enabled) {
				continue
			}
			// Today's and yesterday's time (a long sleep can span midnight)
			for (var back = 1; back >= 0; back--) {
				var occ = new Date(now.getFullYear(), now.getMonth(), now.getDate() - back, a.hour, a.minute, 0, 0)
				var occMs = occ.getTime()
				var dayOk = !a.days || a.days.length === 0 || a.days.indexOf(occ.getDay()) >= 0
				if (dayOk && occMs > since && occMs <= nowMs) {
					ring(a.label, a.hour, a.minute, nowMs - occMs > 2 * 60 * 1000)
					if (!a.days || a.days.length === 0) {
						a.enabled = false // a one-off alarm is done
						changed = true
					}
				}
			}
		}

		var stillSnoozed = []
		for (var j = 0; j < snoozed.length; j++) {
			if (snoozed[j].at <= nowMs) {
				ring(snoozed[j].label, snoozed[j].hour, snoozed[j].minute, false)
			} else {
				stillSnoozed.push(snoozed[j])
			}
		}
		if (stillSnoozed.length !== snoozed.length) {
			snoozed = stillSnoozed
		}

		// Remember when we last looked, once a minute, for the "missed while off" check.
		var minuteChanged = Math.floor(nowMs / 60000) !== Math.floor(since / 60000)
		if (changed) {
			alarms = alarms.slice()
			save()
		}
		if (minuteChanged || changed) {
			Plasmoid.configuration.alarmsLastCheck = nowMs
		}
	}

	// Pick up changes made outside the list (our own save() writes the same JSON back, so no loop).
	property Connections configWatcher: Connections {
		target: Plasmoid.configuration
		function onAlarmsJsonChanged() {
			if (Plasmoid.configuration.alarmsJson !== JSON.stringify(alarmModel.alarms)) {
				alarmModel.load()
			}
		}
	}

	property Timer ticker: Timer {
		interval: 5000
		repeat: true
		running: true
		onTriggered: alarmModel.check()
	}

	Component.onCompleted: {
		load()
		check()
	}
}
