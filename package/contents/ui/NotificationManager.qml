import QtQuick
import org.kde.notification

// Sends Plasma notifications through KNotification, so there is no Python, PyGObject or
// libnotify involved. notify() takes:
//   appName      shown as the notification's application name
//   appIcon      icon name
//   summary      title
//   body         text (a small subset of HTML, as Plasma's notifications allow)
//   soundFile    path or file:// URL of a sound (played by Plasma, so Do Not Disturb mutes it),
//                or the name of a sound from the sound theme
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
				settle('closed')
				destroy()
			}
		}
	}

	property Component actionComponent: Component {
		NotificationAction {}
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
		if (sound) {
			sound = ('' + sound).replace(/^file:\/\//, '')
			hints[sound.indexOf('/') === 0 ? 'sound-file' : 'sound-name'] = sound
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
			action.activated.connect(n.settle.bind(n, id))
			list.push(action)
		}
		n.actions = list

		n.sendEvent()
		return n
	}
}
