import QtQuick
import org.kde.plasma.plasmoid

import "../ErrorType.js" as ErrorType
import "../lib"

QtObject {
	id: googleApiSession

	// The Google login itself lives in the system keyring (see lib/GoogleAuth.qml). The widget
	// only holds a short-lived access token, in memory, never in its config file.
	property var auth: GoogleAuth {}
	property string accessToken: ''
	property double accessTokenExpiresAt: 0

	readonly property bool isSignedIn: Plasmoid.configuration.googleLoggedIn
	// Bumped by every login and logout in the settings, which run in a separate copy of the
	// widget's QML: drop the token from the old login, and forget that it had expired.
	readonly property int loginGeneration: Plasmoid.configuration.googleLoginGeneration
	onLoginGenerationChanged: forgetAccessToken()
	onIsSignedInChanged: forgetAccessToken()

	// Google answers "invalid_grant" when a login is expired or revoked (eg. the OAuth app
	// was left in "Testing" status, whose logins Google expires after 7 days). Retrying can
	// never succeed until the user logs in again, so remember which login died and fail fast
	// instead of asking Google on every poll. Logging in again starts a new generation.
	property int expiredLoginGeneration: -1
	readonly property bool loginExpired: isSignedIn && expiredLoginGeneration === loginGeneration

	// Calendar and Tasks both check the token at the same time on every poll. Share one
	// in-flight refresh between them instead of sending a request each.
	property bool refreshing: false
	property var pendingCallbacks: []

	function forgetAccessToken() {
		accessToken = ''
		accessTokenExpiresAt = 0
		expiredLoginGeneration = -1
	}

	signal accessTokenError(string msg, int errorType)
	signal newAccessToken()
	signal transactionError(string msg)

	Component.onCompleted: {
		transactionError.connect(function(msg) { logger.log(msg) })
	}

	//--- Refresh Credentials
	// Runs callback() once there is a valid access token. If one can't be obtained, it
	// emits accessTokenError (once per failed refresh, not once per caller) and runs
	// errCallback(msg, errorType) instead, so callers never fetch with an expired token.
	function checkAccessToken(callback, errCallback) {
		logger.debug('checkAccessToken')
		if (!accessToken || accessTokenExpiresAt < Date.now() + 60000) {
			updateAccessToken(function(errMsg, errorType) {
				if (errMsg) {
					if (errCallback) {
						errCallback(errMsg, errorType)
					}
				} else {
					callback()
				}
			})
		} else {
			callback()
		}
	}

	function updateAccessToken(callback) {
		if (!isSignedIn) {
			return callback(i18n("Logged out of Google. Please login again."), ErrorType.AuthError)
		}
		if (loginExpired) {
			return callback(loginExpiredMessage(), ErrorType.AuthError)
		}

		var callbacks = pendingCallbacks
		callbacks.push(callback)
		pendingCallbacks = callbacks
		if (refreshing) {
			return
		}
		refreshing = true

		logger.debug('updateAccessToken')
		var generation = loginGeneration
		auth.fetchAccessToken(function(data) {
			refreshing = false
			var waiting = pendingCallbacks
			pendingCallbacks = []

			var errMsg = null
			var errorType = ErrorType.NoError
			if (generation !== googleApiSession.loginGeneration) {
				// Logged in or out while this was running: the answer belongs to the old login.
				errMsg = i18n("The Google login changed. Will try again soon.")
				errorType = ErrorType.NetworkError
			} else if (data && data.access_token) {
				// Never log data: it holds the new access token.
				googleApiSession.applyAccessToken(data)
			} else {
				logger.log('Could not get a Google access token:', data && data.error, data && data.detail)
				if (data && data.error === 'invalid_grant') {
					expiredLoginGeneration = generation
				}
				var e = auth.describeAccessTokenError(data)
				errMsg = e.message
				errorType = e.errorType
			}

			if (errMsg) {
				accessTokenError(errMsg, errorType)
			}
			for (var i = 0; i < waiting.length; i++) {
				waiting[i](errMsg, errorType)
			}
		})
	}

	function loginExpiredMessage() {
		return auth.describeAccessTokenError({ error: 'invalid_grant' }).message
	}

	// Turn a failed Calendar/Tasks API response into a message for the popup.
	// Requests.js passes err as a plain "HTTP Error <status>" string and leaves the
	// response body unparsed in data, so the details have to come from data.
	// https://developers.google.com/calendar/api/guides/errors
	function describeHttpError(err, data, xhr) {
		var httpCode = xhr ? xhr.status : 0
		if (httpCode === 0) {
			return {
				message: i18n("HTTP Error %1: %2", httpCode, i18n("Could not connect")) + '\n' + i18n("Will try again soon."),
				errorType: ErrorType.NetworkError,
			}
		}

		var body = data
		if (typeof body === 'string') {
			try {
				body = JSON.parse(body)
			} catch (e) {
				body = null
			}
		}
		var apiError = body && body.error
		var err0 = apiError && apiError.errors && apiError.errors.length >= 1 ? apiError.errors[0] : {}
		var reason = err0.reason || (apiError && apiError.status) || ''
		var msg = err0.message || (apiError && apiError.message) || String(err)

		var apiDisabled = auth.apiDisabledMessage(body)
		if (apiDisabled) {
			return {
				message: apiDisabled,
				errorType: ErrorType.ClientError,
			}
		}

		var suggestion = i18n("Will try again soon.")
		var errorType = ErrorType.UnknownError
		if (httpCode === 401) {
			// Google refused the access token (eg. revoked early): get a new one next time.
			accessToken = ''
			accessTokenExpiresAt = 0
			suggestion = i18n("Please logout and login to Google Calendar again.")
			errorType = ErrorType.AuthError
		} else if (httpCode === 403 && (err0.domain == 'usageLimits' || reason == 'rateLimitExceeded' || reason == 'userRateLimitExceeded')) {
			suggestion = i18n("Too many web requests. Will try again soon.")
			errorType = ErrorType.ClientError
		} else if (httpCode >= 400 && httpCode < 500) {
			errorType = ErrorType.ClientError
		} else if (httpCode >= 500) {
			errorType = ErrorType.ServerError
		}
		return {
			message: i18n("HTTP Error %1: %2", httpCode, msg) + '\n' + suggestion,
			errorType: errorType,
		}
	}

	function applyAccessToken(data) {
		accessToken = data.access_token
		accessTokenExpiresAt = Date.now() + data.expires_in * 1000
		newAccessToken()
	}

	//---
	property int errorCount: 0
	function getErrorTimeout(n) {
		// Exponential Backoff
		// 43200 seconds is 12 hours, which is a reasonable polling limit when the API is down.
		// After 6 errors, we wait an entire minute.
		// After 11 errors, we wait an entire hour.
		// After 15 errors, we will have waited 9 hours.
		// 16 errors and above uses the upper limit of 12 hour intervals.
		return 1000 * Math.min(43200, Math.pow(2, n))
	}
	// https://stackoverflow.com/questions/28507619/how-to-create-delay-function-in-qml
	function delay(delayTime, callback) {
		var timer = Qt.createQmlObject("import QtQuick 2.0; Timer {}", googleCalendarManager)
		timer.interval = delayTime
		timer.repeat = false
		timer.triggered.connect(callback)
		timer.triggered.connect(function release(){
			timer.triggered.disconnect(callback)
			timer.triggered.disconnect(release)
			timer.destroy()
		})
		timer.start()
	}
	function waitForErrorTimeout(callback) {
		errorCount += 1
		var timeout = getErrorTimeout(errorCount)
		delay(timeout, function(){
			callback()
		})
	}
}
