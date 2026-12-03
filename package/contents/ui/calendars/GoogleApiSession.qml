import QtQuick
import org.kde.plasma.plasmoid

import "../ErrorType.js" as ErrorType
import "../lib/Requests.js" as Requests

QtObject {
	id: googleApiSession

	readonly property string accessToken: Plasmoid.configuration.accessToken

	// Google answers "invalid_grant" when a refresh token is expired or revoked (eg. the
	// OAuth app was left in "Testing" status, whose logins Google expires after 7 days).
	// Retrying can never succeed until the user logs in again, so remember which token
	// died and fail fast instead of hitting Google every poll. Logging in again stores a
	// different refresh token, which clears this automatically.
	property string expiredRefreshToken: ''
	readonly property bool loginExpired: expiredRefreshToken !== '' && expiredRefreshToken === Plasmoid.configuration.refreshToken

	// Calendar and Tasks both check the token at the same time on every poll. Share one
	// in-flight refresh between them instead of sending a request each.
	property bool refreshing: false
	property var pendingCallbacks: []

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
		if (Plasmoid.configuration.accessTokenExpiresAt < Date.now() + 5000) {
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
		var refreshToken = Plasmoid.configuration.refreshToken
		if (!refreshToken) {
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
		fetchNewAccessToken(function(err, data, xhr) {
			refreshing = false
			var waiting = pendingCallbacks
			pendingCallbacks = []

			var errMsg = null
			var errorType = ErrorType.NoError
			if (err) {
				logger.log('Error when using refreshToken:', err, data)
				if (isInvalidGrant(data)) {
					expiredRefreshToken = refreshToken
					errMsg = loginExpiredMessage()
					errorType = ErrorType.AuthError
				} else if (xhr && xhr.status === 0) {
					errMsg = i18n("Could not connect to Google. Will try again soon.")
					errorType = ErrorType.NetworkError
				} else {
					errMsg = i18n("Could not refresh the Google login (%1). Will try again soon.", err)
					errorType = ErrorType.ServerError
				}
			} else {
				// Never log data: it holds the new access token.
				try {
					googleApiSession.applyAccessToken(JSON.parse(data))
				} catch (e) {
					logger.log('Could not parse refreshed access token:', e)
					errMsg = i18n("Could not refresh the Google login. Will try again soon.")
					errorType = ErrorType.ServerError
				}
			}

			if (errMsg) {
				accessTokenError(errMsg, errorType)
			}
			for (var i = 0; i < waiting.length; i++) {
				waiting[i](errMsg, errorType)
			}
		})
	}

	function isInvalidGrant(responseText) {
		try {
			var body = JSON.parse(responseText)
			return body && body.error === 'invalid_grant'
		} catch (e) {
			return false
		}
	}

	function loginExpiredMessage() {
		return i18n("Your Google login has expired. Open the widget's settings → Google Calendar, then logout and login again.")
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

		var suggestion = i18n("Will try again soon.")
		var errorType = ErrorType.UnknownError
		if (httpCode === 401) {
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
		Plasmoid.configuration.accessToken = data.access_token
		Plasmoid.configuration.accessTokenType = data.token_type
		Plasmoid.configuration.accessTokenExpiresAt = Date.now() + data.expires_in * 1000
		newAccessToken()
	}

	function fetchNewAccessToken(callback) {
		logger.debug('fetchNewAccessToken')
		var url = 'https://oauth2.googleapis.com/token'
		Requests.post({
			url: url,
			data: {
				client_id: Plasmoid.configuration.sessionClientId,
				client_secret: Plasmoid.configuration.sessionClientSecret,
				refresh_token: Plasmoid.configuration.refreshToken,
				grant_type: 'refresh_token',
			},
		}, callback)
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
