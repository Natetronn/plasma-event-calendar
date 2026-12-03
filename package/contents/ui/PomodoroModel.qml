import QtQuick
import org.kde.plasma.plasmoid

// A focus cycle: focus, short break, focus, short break ... and a long break after every few
// focus sessions. Runs while the widget does (so with the popup closed), keeps its place across
// restarting Plasma, and counts the focus sessions finished today.
QtObject {
	id: pomodoro

	property string phase: 'focus' // 'focus' | 'short' | 'long'
	property string state: 'idle' // 'idle' | 'running' | 'paused'
	property real finishedAt: 0 // ms, while running
	property int remaining: 0 // seconds, while idle or paused
	property int cycleIndex: 0 // focus sessions finished in the current set
	property int completed: 0 // focus sessions finished today
	property string day: ''

	// What the countdown shows; refreshed every second while running.
	property int secondsLeft: 0

	readonly property bool running: state === 'running'
	readonly property int sessionsBeforeLong: Math.max(1, Plasmoid.configuration.pomodoroSessionsBeforeLongBreak)

	function phaseSeconds(p) {
		var minutes = p === 'focus' ? Plasmoid.configuration.pomodoroFocusMinutes
			: p === 'short' ? Plasmoid.configuration.pomodoroShortBreakMinutes
			: Plasmoid.configuration.pomodoroLongBreakMinutes
		return Math.max(1, minutes) * 60
	}

	function phaseName(p) {
		return p === 'focus' ? i18n("Focus") : p === 'short' ? i18n("Short break") : i18n("Long break")
	}

	function todayKey() {
		var d = new Date()
		return d.getFullYear() + '-' + (d.getMonth() + 1) + '-' + d.getDate()
	}

	function refresh() {
		secondsLeft = state === 'running' ? Math.max(0, Math.ceil((finishedAt - Date.now()) / 1000)) : remaining
	}

	function save() {
		Plasmoid.configuration.pomodoroJson = JSON.stringify({
			phase: phase, state: state, finishedAt: finishedAt, remaining: remaining,
			cycleIndex: cycleIndex, completed: completed, day: day,
		})
	}

	function load() {
		var d = {}
		try {
			d = JSON.parse(Plasmoid.configuration.pomodoroJson || '{}') || {}
		} catch (e) {
			d = {}
		}
		phase = d.phase === 'short' || d.phase === 'long' ? d.phase : 'focus'
		state = d.state === 'running' || d.state === 'paused' ? d.state : 'idle'
		finishedAt = d.finishedAt || 0
		remaining = d.remaining > 0 ? d.remaining : phaseSeconds(phase)
		cycleIndex = d.cycleIndex || 0
		completed = d.completed || 0
		day = d.day || todayKey()
		rollOverDay()
		refresh()
		// It ran out while Plasma was off: ring once and wait, rather than racing through phases.
		if (state === 'running' && finishedAt <= Date.now()) {
			endPhase(false)
		}
	}

	function rollOverDay() {
		if (day !== todayKey()) {
			day = todayKey()
			completed = 0
			cycleIndex = 0
		}
	}

	function start() {
		rollOverDay()
		if (state === 'idle') {
			remaining = phaseSeconds(phase)
		}
		finishedAt = Date.now() + remaining * 1000
		state = 'running'
		refresh()
		save()
	}

	function pause() {
		if (state !== 'running') {
			return
		}
		remaining = Math.max(1, Math.ceil((finishedAt - Date.now()) / 1000))
		state = 'paused'
		refresh()
		save()
	}

	function toggle() {
		if (state === 'running') {
			pause()
		} else {
			start()
		}
	}

	function setPhase(p) {
		phase = p
		remaining = phaseSeconds(p)
		state = 'idle'
		finishedAt = 0
		refresh()
	}

	// Give up the current phase and go to the next one, waiting for Start.
	function skip() {
		if (phase === 'long') {
			cycleIndex = 0 // a skipped long break still starts a fresh set
		}
		setPhase(nextPhase(false))
		save()
	}

	// Back to the start of a fresh focus session (today's count stays).
	function reset() {
		cycleIndex = 0
		setPhase('focus')
		save()
	}

	// After a finished focus session, `countsAsDone` says whether it counts toward the cycle.
	function nextPhase(countsAsDone) {
		if (phase !== 'focus') {
			return 'focus'
		}
		var done = cycleIndex + (countsAsDone ? 1 : 0)
		return done > 0 && done % sessionsBeforeLong === 0 ? 'long' : 'short'
	}

	function endPhase(autoStart) {
		var finished = phase
		var next
		if (finished === 'focus') {
			rollOverDay()
			completed++
			cycleIndex++
			next = cycleIndex % sessionsBeforeLong === 0 ? 'long' : 'short'
		} else {
			if (finished === 'long') {
				cycleIndex = 0
			}
			next = 'focus'
		}

		notifyEnd(finished, next)
		setPhase(next)
		if (autoStart) {
			start()
		} else {
			save()
		}
	}

	function notifyEnd(finished, next) {
		var args = {
			appName: i18n("Focus"),
			appIcon: finished === 'focus' ? "appointment-soon" : "chronometer",
			summary: finished === 'focus' ? i18n("Focus session done") : i18n("Break over"),
			body: finished === 'focus'
				? i18n("Take a %1 minute break", Math.round(phaseSeconds(next) / 60))
				: i18n("Time to focus: %1 minutes", Math.round(phaseSeconds(next) / 60)),
		}
		if (Plasmoid.configuration.timerSfxEnabled) {
			args.soundFile = Plasmoid.configuration.timerSfxFilepath
		}
		try {
			notificationManager.notify(args)
		} catch (e) {
			console.log('[eventcalendar] focus notification failed: ' + e)
		}
	}

	function tick() {
		refresh()
		if (state === 'running' && finishedAt <= Date.now()) {
			endPhase(Plasmoid.configuration.pomodoroAutoStart)
		}
	}

	// A change to the lengths takes effect for a phase that hasn't started.
	property Connections configWatcher: Connections {
		target: Plasmoid.configuration
		function onPomodoroFocusMinutesChanged() { pomodoro.lengthsChanged() }
		function onPomodoroShortBreakMinutesChanged() { pomodoro.lengthsChanged() }
		function onPomodoroLongBreakMinutesChanged() { pomodoro.lengthsChanged() }
		// Changed from outside (our own save() writes the same JSON back, so no loop).
		function onPomodoroJsonChanged() {
			var mine = JSON.stringify({
				phase: pomodoro.phase, state: pomodoro.state, finishedAt: pomodoro.finishedAt, remaining: pomodoro.remaining,
				cycleIndex: pomodoro.cycleIndex, completed: pomodoro.completed, day: pomodoro.day,
			})
			if (Plasmoid.configuration.pomodoroJson !== mine) {
				pomodoro.load()
			}
		}
	}
	function lengthsChanged() {
		if (state === 'idle') {
			remaining = phaseSeconds(phase)
			refresh()
		}
	}

	property Timer ticker: Timer {
		interval: 1000
		repeat: true
		running: pomodoro.running
		onTriggered: pomodoro.tick()
	}

	Component.onCompleted: load()
}
