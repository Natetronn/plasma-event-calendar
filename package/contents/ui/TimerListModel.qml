import QtQuick
import org.kde.plasma.plasmoid

// Extra timers next to the main one: each has a label and a length, and can be started, paused,
// reset and extended by a minute. Stored as JSON, so a running timer survives restarting Plasma
// (one that ran out meanwhile rings once when Plasma is back).
QtObject {
	id: timerListModel

	// [{ id, label, duration (s), state: 'idle' | 'running' | 'paused' | 'done',
	//    finishedAt (ms, running), remaining (s) }]
	property var timers: []
	readonly property bool anyRunning: timers.some(function(t) { return t.state === 'running' })

	function load() {
		try {
			var list = JSON.parse(Plasmoid.configuration.timersJson || '[]')
			timers = Array.isArray(list) ? list : []
		} catch (e) {
			timers = []
		}
		tick()
	}

	function save() {
		Plasmoid.configuration.timersJson = JSON.stringify(timers)
	}

	function update(id, change) {
		timers = timers.map(function(t) {
			if (t.id === id) {
				change(t)
			}
			return t
		})
		save()
	}

	function addTimer(duration, label) {
		var id = 1
		for (var i = 0; i < timers.length; i++) {
			id = Math.max(id, timers[i].id + 1)
		}
		var list = timers.slice()
		list.push({ id: id, label: label || '', duration: duration, state: 'idle', finishedAt: 0, remaining: duration })
		timers = list
		save()
		start(id)
	}

	function start(id) {
		update(id, function(t) {
			if (t.state === 'done') {
				t.remaining = t.duration
			}
			t.finishedAt = Date.now() + t.remaining * 1000
			t.state = 'running'
		})
	}

	function pause(id) {
		update(id, function(t) {
			if (t.state === 'running') {
				t.remaining = Math.max(0, Math.ceil((t.finishedAt - Date.now()) / 1000))
				t.state = 'paused'
			}
		})
	}

	function reset(id) {
		update(id, function(t) {
			t.state = 'idle'
			t.remaining = t.duration
			t.finishedAt = 0
		})
	}

	function addMinute(id) {
		update(id, function(t) {
			t.duration += 60
			if (t.state === 'running') {
				t.finishedAt += 60 * 1000
			}
			t.remaining = t.state === 'running' ? Math.ceil((t.finishedAt - Date.now()) / 1000) : t.remaining + 60
		})
	}

	function remove(id) {
		timers = timers.filter(function(t) { return t.id !== id })
		save()
	}

	function secondsLeft(t) {
		return t.state === 'running' ? Math.max(0, Math.ceil((t.finishedAt - Date.now()) / 1000)) : t.remaining
	}

	function ring(t) {
		var args = {
			appName: i18n("Timer"),
			appIcon: "chronometer",
			summary: t.label || i18n("Timer finished"),
			body: t.label
				? i18n("Timer finished: %1 has passed", timerModel.formatTimer(t.duration))
				: i18n("%1 has passed", timerModel.formatTimer(t.duration)),
		}
		if (Plasmoid.configuration.timerSfxEnabled) {
			args.soundFile = Plasmoid.configuration.timerSfxFilepath
		}
		try {
			notificationManager.notify(args)
		} catch (e) {
			console.log('[eventcalendar] timer notification failed: ' + e)
		}
	}

	// Redraw the countdowns, and finish the timers that ran out.
	property int tickCount: 0
	function tick() {
		var now = Date.now()
		var finishedAny = false
		for (var i = 0; i < timers.length; i++) {
			var t = timers[i]
			if (t.state === 'running' && t.finishedAt <= now) {
				t.state = 'done'
				t.remaining = 0
				finishedAny = true
				ring(t)
			}
		}
		if (finishedAny) {
			timers = timers.slice()
			save()
		}
		tickCount++ // the rows' countdowns depend on this
	}

	property Connections configWatcher: Connections {
		target: Plasmoid.configuration
		function onTimersJsonChanged() {
			if (Plasmoid.configuration.timersJson !== JSON.stringify(timerListModel.timers)) {
				timerListModel.load()
			}
		}
	}

	property Timer ticker: Timer {
		interval: 1000
		repeat: true
		running: timerListModel.anyRunning
		onTriggered: timerListModel.tick()
	}

	Component.onCompleted: load()
}
