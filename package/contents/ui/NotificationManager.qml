import QtQuick
import org.kde.notification

// Sends Plasma notifications through KNotification, so there is no Python, PyGObject or
// libnotify involved. notify() takes:
//   appName      shown as the notification's application name
//   appIcon      icon name
//   summary      title
//   body         text (a small subset of HTML, as Plasma's notifications allow)
//   soundFile    path or file:// URL of a sound. It plays until it ends or the notification is
//                answered or closed, and stays silent while Do Not Disturb mutes sounds.
//   expireTimeout 0 keeps it until it's answered
//   actions      ['id,Label', ...] buttons
// callback(actionId) is called once: with the clicked button's id, or 'closed'. notify() returns
// the notification (null if it couldn't be made); close() it to take it away.
QtObject {
	id: notificationManager

	// Plasma's own, always-installed notification event. An event of our own would need a
	// .notifyrc in the system's data directories, which a widget can't install.
	readonly property string componentName: "plasma_workspace"
	readonly property string eventId: "notification"

	property Component notificationComponent: Component {
		Notification {
			id: notification

			property var callback: null
			property bool settled: false
			property var sound: null

			// A button or a click on the notification answers it: report that and take it away
			// at once, rather than leaving it to Plasma.
			function answer(actionId) {
				settle(actionId)
				close()
			}

			// Reports the outcome once, then frees the notification.
			function settle(actionId) {
				if (!settled) {
					settled = true
					if (typeof callback === 'function') {
						try {
							callback(actionId)
						} catch (e) {
							console.log('[eventcalendar] notification callback failed: ' + e)
						}
					}
				}
			}

			autoDelete: false
			componentName: notificationManager.componentName
			eventId: notificationManager.eventId
			onClosed: {
				try {
					// (Already gone if the sound played to its end.)
					if (sound) {
						sound.stop()
						sound.destroy()
					}
				} catch (e) {
				}
				sound = null
				settle('closed')
				destroy()
			}
		}
	}

	property Component actionComponent: Component {
		NotificationAction {}
	}

	// Plasma can play a sound named in a notification, but it can't be stopped when the
	// notification is answered, so the sound is played here. QtMultimedia and Plasma's
	// notification settings are loaded only when a sound is wanted; where either is missing
	// this falls back to Plasma playing the sound.
	property var notificationSettings: null

	function soundsMuted() {
		try {
			if (!notificationSettings) {
				notificationSettings = Qt.createQmlObject(
					'import org.kde.notificationmanager as NM\nNM.Settings {}',
					notificationManager, 'NotificationSettings')
			}
			var until = notificationSettings.notificationsInhibitedUntil
			return !!notificationSettings.notificationSoundsInhibited
				|| !!notificationSettings.notificationsInhibitedByApplication
				|| (until instanceof Date && !isNaN(until) && until.getTime() > Date.now())
		} catch (e) {
			return false
		}
	}

	// Starts the sound and returns its player; null when it can't be played here.
	function playSound(path) {
		try {
			var player = Qt.createQmlObject(
				'import QtQuick\nimport QtMultimedia\n'
				+ 'MediaPlayer {\n'
				+ '  audioOutput: AudioOutput {}\n'
				+ '  onMediaStatusChanged: if (mediaStatus === MediaPlayer.EndOfMedia'
				+ ' || mediaStatus === MediaPlayer.InvalidMedia) destroy()\n'
				+ '}',
				notificationManager, 'NotificationSound')
			player.source = 'file://' + path
			player.play()
			return player
		} catch (e) {
			console.log('[eventcalendar] could not play a sound: ' + e)
			return null
		}
	}

	function notify(args, callback) {
		logger.debugJSON('NotificationManager.notify', args)

		var n = notificationComponent.createObject(notificationManager, {
			title: args.summary || '',
			text: args.body || '',
			iconName: args.appIcon || '',
			callback: callback,
		})
		if (!n) {
			console.log('[eventcalendar] could not create a notification')
			return null
		}

		// Plasma shows the application name from the notification's own event ("System
		// Notifications"), unless it's given another to display.
		var hints = {}
		if (args.appName) {
			hints['x-kde-display-appname'] = args.appName
		}
		var sound = args.sound || args.soundFile
		if (sound && !soundsMuted()) {
			sound = ('' + sound).replace(/^file:\/\//, '')
			if (sound.indexOf('/') === 0) {
				n.sound = playSound(sound)
				if (!n.sound) {
					hints['sound-file'] = sound
				}
			} else {
				hints['sound-name'] = sound
			}
		}
		n.hints = hints

		if (args.expireTimeout === 0) {
			n.flags = Notification.Persistent
		}

		var list = []
		var actions = args.actions || []
		for (var i = 0; i < actions.length; i++) {
			var parts = ('' + actions[i]).split(',')
			var id = parts.shift()
			var label = parts.join(',')
			var action = actionComponent.createObject(n, { label: label })
			action.activated.connect(n.answer.bind(n, id))
			list.push(action)
		}
		n.actions = list

		// Clicking the notification itself
		var defaultAction = actionComponent.createObject(n, { label: '' })
		defaultAction.activated.connect(n.answer.bind(n, 'default'))
		n.defaultAction = defaultAction

		n.sendEvent()
		return n
	}
}
