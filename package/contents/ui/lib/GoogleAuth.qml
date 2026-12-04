import QtQuick

import "../ErrorType.js" as ErrorType

// Runs scripts/google_auth.py, which keeps the Google login in the system keyring. QML only
// ever gets short-lived access tokens from it; the refresh token never leaves the script.
QtObject {
	id: googleAuth

	readonly property string scriptPath: decodeURIComponent(('' + Qt.resolvedUrl("../../scripts/google_auth.py")).replace('file://', ''))

	property var executable: ExecUtil {}

	// callback(data): the script's JSON answer, or {error: 'bad_output', detail} if it didn't
	// answer (eg. python3 is missing). Never log data: it can hold an access token.
	function run(command, callback) {
		executable.exec(['python3', scriptPath, command], function(cmd, exitCode, exitStatus, stdout, stderr) {
			var data = null
			try {
				data = JSON.parse(('' + stdout).trim())
			} catch (e) {
				var lines = ('' + stderr).trim().split('\n')
				data = { error: 'bad_output', detail: lines[lines.length - 1] || ('exit code ' + exitCode) }
			}
			callback(data)
		})
	}

	function fetchAccessToken(callback) { run('access-token', callback) }
	function logout(callback) { run('logout', callback) }
	function status(callback) { run('status', callback) }

	// The script's "keyring could not be used" answers, as a message for the user.
	function describeKeyringError(code, detail) {
		if (code === 'secret_tool_missing') {
			return i18n("The Google login is kept in the system keyring, which needs the secret-tool command. Install it (package libsecret-tools on Debian and Ubuntu, libsecret on most other distributions), then try again.")
		} else {
			return i18n("Could not use the system keyring (KWallet) for the Google login: %1", detail || code)
		}
	}

	// Google's answer when the Calendar or Tasks API isn't turned on in the user's Google Cloud
	// project (403, reason "accessNotConfigured", filed under the "usageLimits" domain, so it
	// must be checked before any rate-limit handling). Returns a message, or '' if body (the
	// parsed or raw error response) is something else.
	function apiDisabledMessage(body) {
		if (typeof body === 'string') {
			try {
				body = JSON.parse(body)
			} catch (e) {
				return ''
			}
		}
		var apiError = body && body.error
		if (!apiError || typeof apiError !== 'object') {
			return ''
		}
		var reasons = (apiError.errors || []).map(function(e) { return e.reason })
		var details = (apiError.details || []).map(function(d) { return d && d.reason })
		if (reasons.indexOf('accessNotConfigured') < 0 && details.indexOf('SERVICE_DISABLED') < 0) {
			return ''
		}
		var apiName = /Google Tasks API/.test(apiError.message || '') ? 'Google Tasks API' : 'Google Calendar API'
		return i18n("The %1 is turned off in your Google Cloud project. Open API Library in Google Cloud (step 4 of the setup steps on the Google Calendar settings page), enable the Google Calendar API and the Google Tasks API, then wait a few minutes and try again.", apiName)
	}

	// An access-token error, as {message, errorType} for the widget.
	function describeAccessTokenError(data) {
		var code = data && data.error ? data.error : 'bad_output'
		var detail = data && data.detail ? data.detail : ''
		if (code === 'not_signed_in') {
			return {
				message: i18n("Logged out of Google. Please login again."),
				errorType: ErrorType.AuthError,
			}
		} else if (code === 'invalid_grant') {
			return {
				message: i18n("Your Google login has expired. Open the widget's settings → Google Calendar, then logout and login again."),
				errorType: ErrorType.AuthError,
			}
		} else if (code === 'network') {
			return {
				message: i18n("Could not connect to Google. Will try again soon."),
				errorType: ErrorType.NetworkError,
			}
		} else if (code === 'secret_tool_missing') {
			return {
				message: describeKeyringError(code, detail),
				errorType: ErrorType.AuthError,
			}
		} else if (code === 'keyring') {
			return {
				message: describeKeyringError(code, detail) + '\n' + i18n("Will try again soon."),
				errorType: ErrorType.ServerError,
			}
		} else {
			return {
				message: i18n("Could not refresh the Google login (%1). Will try again soon.", detail || code),
				errorType: ErrorType.ServerError,
			}
		}
	}
}
