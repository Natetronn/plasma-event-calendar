import QtQuick
import org.kde.plasma.plasmoid

import "../lib"
import "../lib/Requests.js" as Requests

Item {
	id: session

	Logger {
		id: logger
		showDebug: Plasmoid.configuration.debugging
	}

	GoogleAuth { id: googleAuth }

	// Active Session. The login itself is in the system keyring; the config only says whether
	// there is one.
	readonly property bool isLoggedIn: Plasmoid.configuration.googleLoggedIn
	readonly property bool needsRelog: isLoggedIn && Plasmoid.configuration.latestClientId != Plasmoid.configuration.sessionClientId
	// Logged out by an upgrade (see ConfigMigration.qml), or by a much older version.
	readonly property bool relogNotice: !isLoggedIn && (Plasmoid.configuration.googleRelogNeeded || !!Plasmoid.configuration.access_token)

	// From the keyring (see refreshStatus): the client whose secret is saved there, so logging
	// in again with it doesn't need the secret pasted again; and why the keyring can't be used.
	property string savedClientId: ''
	property string keyringProblem: ''

	// A short-lived access token for listing calendars and task lists here, in memory only.
	property string accessToken: ''
	property double accessTokenExpiresAt: 0

	// Data
	property var m_calendarList: ConfigSerializedString {
		id: m_calendarList
		configKey: 'calendarList'
		defaultValue: []
	}
	property alias calendarList: m_calendarList.value

	property var m_calendarIdList: ConfigSerializedString {
		id: m_calendarIdList
		configKey: 'calendarIdList'
		defaultValue: []

		function serialize() {
			Plasmoid.configuration[configKey] = value.join(',')
		}
		function deserialize() {
			value = configValue.split(',')
		}
	}
	property alias calendarIdList: m_calendarIdList.value

	property var m_tasklistList: ConfigSerializedString {
		id: m_tasklistList
		configKey: 'tasklistList'
		defaultValue: []
	}
	property alias tasklistList: m_tasklistList.value

	property var m_tasklistIdList: ConfigSerializedString {
		id: m_tasklistIdList
		configKey: 'tasklistIdList'
		defaultValue: []

		function serialize() {
			Plasmoid.configuration[configKey] = value.join(',')
		}
		function deserialize() {
			value = configValue.split(',')
		}
	}
	property alias tasklistIdList: m_tasklistIdList.value

	// Names given to calendars and task lists on the settings page: {id: name}. Kept after
	// logout, like the colours a user picks, since they're only names.
	property var m_googleLabels: ConfigSerializedString {
		id: m_googleLabels
		configKey: 'googleLabels'
		defaultValue: ({})
	}
	property alias googleLabels: m_googleLabels.value

	// label '' goes back to Google's name.
	function setGoogleLabel(id, label) {
		var labels = Object.assign({}, googleLabels)
		if (label) {
			labels[id] = label
		} else {
			delete labels[id]
		}
		googleLabels = labels
	}


	//--- Signals
	signal newAccessToken()
	signal sessionReset()
	signal error(string err)


	//---
	// Logging in, keeping the login and refreshing it are all done by scripts/google_auth.py
	// (Google's loopback redirect flow for desktop apps, with PKCE): see that script for why.
	// A Desktop app client accepts any http://127.0.0.1:port redirect, so nothing about the
	// port has to be set up in Google Cloud.
	// A shell expression, not a literal path: the per-user runtime dir (mode 0700) instead of the
	// shared /tmp, where another user could read or pre-create the file. Only ever used
	// unquoted in our own commands; it contains nothing user-supplied.
	readonly property string oauthResultFile: '"${XDG_RUNTIME_DIR:-$HOME/.cache}/plasma-eventcalendar-oauth-result"'
	property bool loggingIn: false

	ExecUtil { id: oauthExecutable }

	Component.onCompleted: refreshStatus()

	function refreshStatus() {
		googleAuth.status(function(data) {
			if (data && data.keyring === 'ok') {
				savedClientId = data.client_id || ''
				keyringProblem = ''
			} else if (data && data.keyring) {
				savedClientId = ''
				keyringProblem = googleAuth.describeKeyringError(data.keyring, data.detail)
			} else {
				savedClientId = ''
				keyringProblem = i18n("Could not run the Google login script (%1). It needs python3.", (data && data.detail) || '')
			}
		})
	}

	// A Client Secret is needed to log in: typed in, or saved in the keyring for this client.
	function canLogin(clientId, clientSecret) {
		return !!clientId && (!!clientSecret || clientId === savedClientId)
	}

	function describeLoginError(code, detail) {
		if (code === 'access_denied') {
			return i18n("Google login was cancelled.")
		} else if (code === 'client_user_mismatch') {
			return i18n("This login client was made in Personal mode, so only the Google account that created it can log in. Log in with that account, or create a client while signed in as the account you want to use.")
		} else if (code === 'timeout') {
			return i18n("Google login timed out. Please try again.")
		} else if (code === 'missing_client_secret') {
			return i18n("Paste the Client Secret again: the one saved in the system keyring is for a different Client ID.")
		} else if (code === 'missing_scopes') {
			var names = {
				calendar_events: i18n("view and edit events"),
				calendar_list: i18n("see your list of calendars"),
				tasks: i18n("Google Tasks"),
			}
			var missing = (detail || '').split(',').map(function(name) { return names[name] || name })
			return i18n("Google didn't give the widget access to: %1. Login again and tick every box on Google's permissions page.", missing.join(', '))
		} else if (code === 'no_refresh_token') {
			return i18n("Google didn't return a lasting login. Please try again.")
		} else if (code === 'network') {
			return i18n("Could not connect to Google: %1", detail)
		} else if (code === 'secret_tool_missing' || code === 'keyring') {
			return googleAuth.describeKeyringError(code, detail)
		} else if (code === 'token') {
			return i18n("Google refused the login: %1. Check the Client ID and Client Secret.", detail)
		} else {
			return i18n("Google login failed: %1", detail ? code + ' (' + detail + ')' : code)
		}
	}

	// Plasma's "executable" DataSource engine only reports a command's result once the
	// process exits - confirmed live that it never reliably does so for this specific
	// long-running/blocking script (every other command in this app is near-instant, this
	// one blocks for however long the user takes in the browser). So the script is
	// launched backgrounded (the launch itself returns immediately, matching the pattern
	// that's proven to work) and its result is picked up by polling a result file with
	// quick, separate commands instead of waiting on this one long-lived process directly.
	function login() {
		if (loggingIn) {
			return
		}
		loggingIn = true
		var args = [
			'python3', googleAuth.scriptPath, 'login',
			'--client-id', Plasmoid.configuration.latestClientId,
		]
		// A Desktop app client's secret isn't confidential (Google says so for installed apps;
		// PKCE protects the login), so the command line is acceptable for it. Left out when the
		// keyring already has it.
		if (Plasmoid.configuration.latestClientSecret) {
			args.push('--client-secret', Plasmoid.configuration.latestClientSecret)
		}
		var launchCmd = args.map(oauthExecutable.wrapToken).join(' ') + ' --result-file ' + oauthResultFile
		oauthExecutable.exec('rm -f ' + oauthResultFile + '; ' + launchCmd + ' > /dev/null 2>&1 &')
		pollLoginResultTimer.attempts = 0
		pollLoginResultTimer.start()
	}

	function cancelLogin() {
		pollLoginResultTimer.stop()
		loggingIn = false
	}

	Timer {
		id: pollLoginResultTimer
		interval: 1000
		repeat: true
		property int attempts: 0
		onTriggered: {
			attempts += 1
			if (attempts > 200) { // the script's own 180s timeout, plus slack
				stop()
				loggingIn = false
				session.error(describeLoginError('timeout'))
				return
			}
			oauthExecutable.exec('cat ' + oauthResultFile + ' 2>/dev/null', function(cmd, exitCode, exitStatus, stdout, stderr) {
				var line = stdout.trim()
				if (!line) {
					return // Not written yet; keep polling.
				}
				pollLoginResultTimer.stop()
				loggingIn = false
				oauthExecutable.exec('rm -f ' + oauthResultFile)
				if (line === 'OK') {
					session.loginSucceeded()
				} else if (line.indexOf('ERROR:') === 0) {
					var rest = line.substr('ERROR:'.length)
					var sep = rest.indexOf(':')
					var code = sep >= 0 ? rest.substr(0, sep) : rest
					var detail = sep >= 0 ? rest.substr(sep + 1) : ''
					session.error(describeLoginError(code, detail))
					refreshStatus()
				} else {
					session.error(i18n("Google login failed: unexpected response from the login script."))
				}
			})
		}
	}

	function loginSucceeded() {
		var clientId = Plasmoid.configuration.latestClientId
		Plasmoid.configuration.sessionClientId = clientId
		// The secret is in the keyring now; don't leave a copy in the config file.
		Plasmoid.configuration.latestClientSecret = ''
		Plasmoid.configuration.access_token = ''
		Plasmoid.configuration.googleRelogNeeded = false
		Plasmoid.configuration.googleLoginGeneration = Plasmoid.configuration.googleLoginGeneration + 1
		Plasmoid.configuration.googleLoggedIn = true
		savedClientId = clientId
		keyringProblem = ''
		accessToken = ''
		accessTokenExpiresAt = 0
		newAccessToken()
	}

	// callback(accessToken) once there is a valid one; reports an error otherwise.
	function withAccessToken(callback) {
		if (accessToken && accessTokenExpiresAt > Date.now() + 60000) {
			return callback(accessToken)
		}
		googleAuth.fetchAccessToken(function(data) {
			if (data && data.access_token) {
				// Never log data: it holds the access token.
				accessToken = data.access_token
				accessTokenExpiresAt = Date.now() + data.expires_in * 1000
				callback(accessToken)
			} else {
				logger.log('Could not get a Google access token:', data && data.error, data && data.detail)
				session.error(googleAuth.describeAccessTokenError(data).message)
			}
		})
	}

	onNewAccessToken: updateData()

	function updateData() {
		updateCalendarList()
		updateTasklistList()
	}

	function updateCalendarList() {
		logger.debug('updateCalendarList')
		withAccessToken(function(token) {
			fetchGCalCalendars({
				accessToken: token,
			}, function(err, data, xhr) {
				// Check for errors
				if (err || data.error) {
					handleError(err, data)
					return
				}
				m_calendarList.value = data.items
			})
		})
	}

	function fetchGCalCalendars(args, callback) {
		var url = 'https://www.googleapis.com/calendar/v3/users/me/calendarList'
		Requests.getJSON({
			url: url,
			headers: {
				"Authorization": "Bearer " + args.accessToken,
			}
		}, function(err, data, xhr) {
			// console.log('fetchGCalCalendars.response', err, data, xhr && xhr.status)
			if (!err && data && data.error) {
				return callback('fetchGCalCalendars error', data, xhr)
			}
			logger.debugJSON('fetchGCalCalendars.response.data', data)
			callback(err, data, xhr)
		})
	}

	function updateTasklistList() {
		logger.debug('updateTasklistList')
		withAccessToken(function(token) {
			fetchGoogleTasklistList({
				accessToken: token,
			}, function(err, data, xhr) {
				// Check for errors
				if (err || data.error) {
					handleError(err, data)
					return
				}
				m_tasklistList.value = data.items
			})
		})
	}

	function fetchGoogleTasklistList(args, callback) {
		var url = 'https://www.googleapis.com/tasks/v1/users/@me/lists'
		Requests.getJSON({
			url: url,
			headers: {
				"Authorization": "Bearer " + args.accessToken,
			}
		}, function(err, data, xhr) {
			logger.debug('fetchGoogleTasklistList.response', err, xhr && xhr.status)
			if (!err && data && data.error) {
				return callback('fetchGoogleTasklistList error', data, xhr)
			}
			logger.debugJSON('fetchGoogleTasklistList.response.data', data)
			callback(err, data, xhr)
		})
	}

	// Revokes the login at Google and removes it from the keyring (the client ID and secret
	// stay there, for the next login), then forgets it here.
	function logout() {
		googleAuth.logout(function(data) {
			if (!data || data.error) {
				var reason = data && (data.error === 'secret_tool_missing' || data.error === 'keyring')
					? googleAuth.describeKeyringError(data.error, data.detail)
					: ((data && (data.detail || data.error)) || '')
				session.error(i18n("Logged out here, but the login could not be removed from the system keyring: %1", reason))
			} else if (!data.revoked) {
				logger.log('logout: Google did not confirm revoking the login (offline?)')
			}
		})
		Plasmoid.configuration.googleLoggedIn = false
		Plasmoid.configuration.googleLoginGeneration = Plasmoid.configuration.googleLoginGeneration + 1
		Plasmoid.configuration.sessionClientId = ''
		accessToken = ''
		accessTokenExpiresAt = 0

		// Delete relevant data
		// TODO: only target google calendar data
		// TODO: Make a signal?
		Plasmoid.configuration.agendaNewEventLastCalendarId = ''
		calendarList = []
		calendarIdList = []
		tasklistList = []
		tasklistIdList = []
		sessionReset()
	}

	// https://developers.google.com/calendar/v3/errors
	function handleError(err, data) {
		// Requests.getJSON only parses a successful response; an error's body arrives as text.
		if (typeof data === 'string') {
			try {
				data = JSON.parse(data)
			} catch (e) {
				data = null
			}
		}
		var apiDisabled = googleAuth.apiDisabledMessage(data)
		if (apiDisabled) {
			session.error(apiDisabled)
		} else if (data && data.error && data.error_description) {
			var errorMessage = '' + data.error + ' (' + data.error_description + ')'
			session.error(errorMessage)
		} else if (data && data.error && data.error.message && typeof data.error.code !== "undefined") {
			var errorMessage = '' + data.error.message + ' (' + data.error.code + ')'
			session.error(errorMessage)
		} else if (err) {
			session.error(err)
		}
	}
}
