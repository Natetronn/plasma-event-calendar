import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid

import ".."
import "../lib"
import "../lib/Requests.js" as Requests
import "../Shared.js" as Shared

ConfigPage {
	id: page

	function alphaColor(c, a) {
		return Qt.rgba(c.r, c.g, c.b, a)
	}
	readonly property color readablePositiveTextColor: Qt.tint(Kirigami.Theme.textColor, alphaColor(Kirigami.Theme.positiveTextColor, 0.5))
	readonly property color readableNegativeTextColor: Qt.tint(Kirigami.Theme.textColor, alphaColor(Kirigami.Theme.negativeTextColor, 0.5))

	function sortByKey(key, a, b){
		if (typeof a[key] === "string") {
			return a[key].toLowerCase().localeCompare(b[key].toLowerCase())
		} else if (typeof a[key] === "number") {
			return a[key] - b[key]
		} else {
			return 0
		}
	}
	function sortArr(arr, predicate) {
		if (typeof predicate === "string") { // predicate is a key
			predicate = sortByKey.bind(null, predicate)
		}
		return arr.concat().sort(predicate)
	}

	// The keyring already has the secret for the Client ID in the field.
	readonly property bool secretSaved: !!page.cfgGet('latestClientId') && page.cfgGet('latestClientId') === googleLoginManager.savedClientId
	readonly property bool canLogin: googleLoginManager.canLogin(page.cfgGet('latestClientId'), page.cfgGet('latestClientSecret'))

	// Which calendars and task lists are ticked, and the names given to them, wait for Apply like
	// the rest of the settings (Cancel drops them). Login and logout save at once.
	function pendingIdList(key) {
		var value = page.cfgGet(key)
		return value ? value.split(',') : []
	}
	function pendingLabels() {
		return Shared.parseGoogleLabels(page.cfgGet('googleLabels'))
	}
	// label '' goes back to Google's name.
	function setLabel(id, label) {
		var labels = pendingLabels()
		if (label) {
			labels[id] = label
		} else {
			delete labels[id]
		}
		page.cfgSet('googleLabels', Object.keys(labels).length > 0 ? Shared.base64Encode(JSON.stringify(labels)) : '')
	}

	GoogleLoginManager {
		id: googleLoginManager

		onCalendarListChanged: {
			calendarsModel.clear()
			var labels = page.pendingLabels()
			var calendarIdList = page.pendingIdList('calendarIdList')
			var rows = calendarList.map(function(item) {
				var isPrimary = item.primary === true
				// Google's name: the one the user gave a calendar they subscribe to, else its own.
				var googleName = item.summaryOverride || item.summary
				return {
					calendarId: item.id,
					name: labels[item.id] || googleName,
					googleName: googleName,
					description: item.description,
					backgroundColor: item.backgroundColor,
					foregroundColor: item.foregroundColor,
					show: calendarIdList.indexOf(item.id) >= 0 || (isPrimary && calendarIdList.indexOf('primary') >= 0),
					isReadOnly: item.accessRole == "reader",
				}
			})
			sortArr(rows, "name").forEach(function(row) {
				calendarsModel.append(row)
			})
		}

		onTasklistListChanged: {
			tasklistsModel.clear()
			var labels = page.pendingLabels()
			var tasklistIdList = page.pendingIdList('tasklistIdList')
			var rows = tasklistList.map(function(item) {
				return {
					tasklistId: item.id,
					name: labels[item.id] || item.title,
					googleName: item.title,
					description: '',
					// Google Tasks' own blue (the theme's highlight colour isn't available here, so
					// this used to come out black).
					backgroundColor: "#1a73e8",
					foregroundColor: "#ffffff",
					show: tasklistIdList.indexOf(item.id) >= 0,
					isReadOnly: false,
				}
			})
			sortArr(rows, "name").forEach(function(row) {
				tasklistsModel.append(row)
			})
		}

		onError: function(err) { messageWidget.err(err) }
		onKeyringProblemChanged: page.updateNotices()
		onRelogNoticeChanged: page.updateNotices()
	}

	function updateNotices() {
		if (googleLoginManager.keyringProblem) {
			keyringMessage.err(googleLoginManager.keyringProblem)
		} else {
			keyringMessage.close()
		}
		if (googleLoginManager.relogNotice) {
			relogMessage.info(i18n("The Google login is now kept in your system keyring instead of the widget's settings file, and asks Google only for what the widget uses: your events, your list of calendars, and Google Tasks. Please login again."))
		} else {
			relogMessage.close()
		}
	}


	HeaderText {
		text: i18n("Login")
	}
	MessageWidget {
		id: messageWidget
	}
	// MessageWidget drops a visible: binding once it has loaded, so these two are shown and
	// hidden from updateNotices() instead.
	MessageWidget {
		id: keyringMessage
		closeButtonVisible: false
	}
	ColumnLayout {
		visible: googleLoginManager.isLoggedIn
		QQC2.Label {
			Layout.fillWidth: true
			text: i18n("Logged in. Your calendars sync automatically. The login is kept in your system keyring.")
			color: readablePositiveTextColor
			wrapMode: Text.Wrap
		}
		QQC2.Button {
			text: i18n("Logout")
			onClicked: {
				googleLoginManager.logout()
				calendarsModel.clear()
				tasklistsModel.clear()
				// Logout cleared the ticks; don't let Apply bring back ones still waiting.
				var pending = Object.assign({}, page.cfgPending)
				delete pending.calendarIdList
				delete pending.tasklistIdList
				page.cfgPending = pending
			}
		}
		MessageWidget {
			visible: googleLoginManager.needsRelog
			text: i18n("Widget has been updated. Please logout and login to Google Calendar again.")
		}
	}
	ColumnLayout {
		visible: !googleLoginManager.isLoggedIn

		MessageWidget {
			id: relogMessage
			closeButtonVisible: false
		}

		QQC2.Label {
			Layout.fillWidth: true
			text: i18n("Google requires each user to have their own (free) login client. Set one up once in Google Cloud, then paste its Client ID and Client Secret below.")
			wrapMode: Text.Wrap
		}

		// The console walkthrough folds away once a Client ID has been entered.
		QQC2.ToolButton {
			id: setupStepsToggle
			checkable: true
			checked: !page.cfgGet('latestClientId')
			icon.name: checked ? "arrow-down" : "arrow-right"
			text: i18n("Setup steps in Google Cloud (about 3 minutes)")
		}

		ColumnLayout {
			visible: setupStepsToggle.checked
			Layout.fillWidth: true
			Layout.leftMargin: Kirigami.Units.gridUnit
			spacing: Kirigami.Units.smallSpacing

			// Google's "Personal" user type: only the account that created the client can log
			// in with it, and in return there is no branding, no publishing, no unverified-app
			// warning and no 7-day login expiry. https://support.google.com/cloud/answer/15544987
			LinkText {
				Layout.fillWidth: true
				text: i18n("1. In your browser, sign in to Google with <b>the account whose calendar you want to see</b> (only that account will be able to use this login client). Then open Google Cloud's <a href=\"%1\">Personal mode setup</a>.", "https://console.cloud.google.com/auth/overview/personal")
				wrapMode: Text.Wrap
			}
			QQC2.Label {
				Layout.fillWidth: true
				text: i18n("2. Keep the suggested new project (or name it), choose application type <b>Desktop app</b>, accept the terms and click Continue.")
				wrapMode: Text.Wrap
				textFormat: Text.RichText
			}
			QQC2.Label {
				Layout.fillWidth: true
				text: i18n("3. <b>Copy the Client ID and Client Secret into the two fields below right away:</b> Google shows the secret only once. (If you lose it, open the client in Google Cloud and click \"Add secret\" for a new one.)")
				wrapMode: Text.Wrap
				textFormat: Text.RichText
			}
			LinkText {
				Layout.fillWidth: true
				text: i18n("4. Open <a href=\"%1\">API Library</a> and enable the <b>Google Calendar API</b> and <b>Google Tasks API</b> for that project.", "https://console.cloud.google.com/apis/library")
				wrapMode: Text.Wrap
			}
			QQC2.Label {
				Layout.fillWidth: true
				text: i18n("That's all: no publishing or review, and the login doesn't expire. When you log in, tick every box on Google's permissions page.")
				wrapMode: Text.Wrap
			}

			// The older way, for a client that other Google accounts must be able to use too.
			QQC2.ToolButton {
				id: externalStepsToggle
				checkable: true
				checked: false
				icon.name: checked ? "arrow-down" : "arrow-right"
				text: i18n("Need other Google accounts to use the same client? Set up an External app instead")
			}
			ColumnLayout {
				visible: externalStepsToggle.checked
				Layout.fillWidth: true
				Layout.leftMargin: Kirigami.Units.gridUnit
				spacing: Kirigami.Units.smallSpacing

				LinkText {
					Layout.fillWidth: true
					text: i18n("1. Open <a href=\"%1\">Google Cloud Console</a> and create a project (or pick an existing one) from the project dropdown at the top.", "https://console.cloud.google.com/projectcreate")
					wrapMode: Text.Wrap
				}
				LinkText {
					Layout.fillWidth: true
					text: i18n("2. Open <a href=\"%1\">Google Auth Platform</a> and click \"Get started\". Choose user type <b>External</b>, fill in an app name and your email, and finish the wizard.", "https://console.cloud.google.com/auth/overview")
					wrapMode: Text.Wrap
				}
				QQC2.Label {
					Layout.fillWidth: true
					text: i18n("3. On the \"Branding\" tab, fill in <b>Application home page</b> and <b>Application privacy policy link</b>, and add that site's domain under <b>Authorized domains</b>: Google requires them for a published app. Any page you control works, eg. this widget's GitHub page (https://github.com/Natetronn/plasma-event-calendar) with github.com as the domain. Leave the logo empty, since a logo makes Google require a review. Click Save.")
					wrapMode: Text.Wrap
					textFormat: Text.RichText
				}
				QQC2.Label {
					Layout.fillWidth: true
					text: i18n("4. <b>Important:</b> on the \"Audience\" tab, click <b>Publish app</b> and confirm, so the publishing status is \"In production\". Don't leave it in \"Testing\": Google expires a Testing app's logins after 7 days, so you'd have to log in again every week. Personal use needs no review from Google, even though the confirm dialog mentions verification. When you log in, Google warns that the app isn't verified; click \"Advanced\" and then \"Go to (your app name)\" to continue. An unverified app can be used by up to 100 Google accounts.")
					wrapMode: Text.Wrap
					textFormat: Text.RichText
				}
				LinkText {
					Layout.fillWidth: true
					text: i18n("5. Open <a href=\"%1\">API Library</a> and enable the <b>Google Calendar API</b> and <b>Google Tasks API</b> for this project.", "https://console.cloud.google.com/apis/library")
					wrapMode: Text.Wrap
				}
				LinkText {
					Layout.fillWidth: true
					text: i18n("6. Open <a href=\"%1\">Clients</a>, click \"Create Client\", choose application type <b>Desktop app</b>, give it any name, and create it. (Desktop app clients don't need a redirect URI added — Google automatically allows any http://127.0.0.1:port address for this client type.)", "https://console.cloud.google.com/auth/clients")
					wrapMode: Text.Wrap
				}
				QQC2.Label {
					Layout.fillWidth: true
					text: i18n("7. Copy the Client ID and Client Secret into the two fields below right away: Google shows the secret only once.")
					wrapMode: Text.Wrap
				}
			}
		} // setup steps

		RowLayout {
			QQC2.Label {
				text: i18n("Client ID:")
				Layout.preferredWidth: clientSecretLabel.implicitWidth
				horizontalAlignment: Text.AlignRight
			}
			ConfigString {
				configKey: 'latestClientId'
				placeholderText: i18n("Eg: 1234567890-abc...xyz.apps.googleusercontent.com")
				Layout.fillWidth: true
			}
		}
		RowLayout {
			QQC2.Label {
				id: clientSecretLabel
				text: i18n("Client Secret:")
			}
			ConfigString {
				configKey: 'latestClientSecret'
				placeholderText: page.secretSaved ? i18n("Saved in the system keyring") : i18n("Eg: GOCSPX-...")
				Layout.fillWidth: true
			}
		}

		RowLayout {
			QQC2.Button {
				text: googleLoginManager.loggingIn ? i18n("Waiting for browser…") : i18n("Login with Google")
				enabled: !googleLoginManager.loggingIn && page.canLogin
				onClicked: {
					page.cfgFlush() // the login reads the saved Client ID and Secret
					googleLoginManager.login()
				}
			}
			QQC2.BusyIndicator {
				visible: googleLoginManager.loggingIn
				running: visible
				implicitWidth: Kirigami.Units.iconSizes.small
				implicitHeight: implicitWidth
			}
			QQC2.Label {
				visible: !googleLoginManager.loggingIn && !page.canLogin
				text: i18n("(fill in the Client ID and Client Secret above first)")
				color: readableNegativeTextColor
			}
		}
	}

	RowLayout {
		Layout.fillWidth: true
		visible: googleLoginManager.isLoggedIn

		HeaderText {
			text: i18n("Calendars")
		}

		QQC2.Button {
			icon.name: "view-refresh"
			text: i18n("Refresh")
			onClicked: googleLoginManager.updateCalendarList()
		}
	}
	ColumnLayout {
		spacing: Kirigami.Units.smallSpacing * 2
		Layout.fillWidth: true
		visible: googleLoginManager.isLoggedIn

		ListModel {
			id: calendarsModel

			signal calendarsShownChanged()

			onCalendarsShownChanged: {
				var calendarIdList = []
				for (var i = 0; i < calendarsModel.count; i++) {
					var item = calendarsModel.get(i)
					if (item.show) {
						calendarIdList.push(item.calendarId)
					}
				}
				page.cfgSet('calendarIdList', calendarIdList.join(','))
			}
		}

		ColumnLayout {
			Layout.fillWidth: true

			Repeater {
				model: calendarsModel
				delegate: GoogleListRow {
					name: model.name
					googleName: model.googleName
					backgroundColor: model.backgroundColor
					checked: model.show
					isReadOnly: model.isReadOnly

					onToggled: function(checked) {
						calendarsModel.setProperty(index, 'show', checked)
						calendarsModel.calendarsShownChanged()
					}
					onRenamed: function(label) {
						calendarsModel.setProperty(index, 'name', label || model.googleName)
						page.setLabel(model.calendarId, label)
					}
				}
			}
		}
	}

	RowLayout {
		Layout.fillWidth: true
		visible: googleLoginManager.isLoggedIn

		HeaderText {
			text: i18n("Tasks")

			Image {
				source: Qt.resolvedUrl("../../icons/google_tasks_96px.png")
				smooth: true
				anchors.leftMargin: parent.contentWidth + Kirigami.Units.smallSpacing
				anchors.left: parent.left
				anchors.verticalCenter: parent.verticalCenter
				width: Kirigami.Units.iconSizes.smallMedium
				height: Kirigami.Units.iconSizes.smallMedium
			}
		}

		QQC2.Button {
			icon.name: "view-refresh"
			text: i18n("Refresh")
			onClicked: googleLoginManager.updateTasklistList()
		}
	}
	ColumnLayout {
		spacing: Kirigami.Units.smallSpacing * 2
		Layout.fillWidth: true
		visible: googleLoginManager.isLoggedIn

		ListModel {
			id: tasklistsModel

			signal tasklistsShownChanged()

			onTasklistsShownChanged: {
				var tasklistIdList = []
				for (var i = 0; i < tasklistsModel.count; i++) {
					var item = tasklistsModel.get(i)
					if (item.show) {
						tasklistIdList.push(item.tasklistId)
					}
				}
				page.cfgSet('tasklistIdList', tasklistIdList.join(','))
			}
		}

		ColumnLayout {
			Layout.fillWidth: true

			Repeater {
				model: tasklistsModel
				delegate: GoogleListRow {
					name: model.name
					googleName: model.googleName
					backgroundColor: model.backgroundColor
					checked: model.show
					isReadOnly: model.isReadOnly

					onToggled: function(checked) {
						tasklistsModel.setProperty(index, 'show', checked)
						tasklistsModel.tasklistsShownChanged()
					}
					onRenamed: function(label) {
						tasklistsModel.setProperty(index, 'name', label || model.googleName)
						page.setLabel(model.tasklistId, label)
					}
				}
			}
		}
	}

	HeaderText {
		text: i18n("Options")
		visible: googleLoginManager.isLoggedIn
	}

	ColumnLayout {
		Layout.fillWidth: true
		visible: googleLoginManager.isLoggedIn

		ConfigRadioButtonGroup {
			id: googleEventClickAction
			label: i18n("Event Click:")
			configKey: 'googleEventClickAction'
			model: [
				{ value: 'WebEventView', text: i18n("Open Web Event View") },
				{ value: 'WebMonthView', text: i18n("Open Web Month View") },
			]
		}

		ConfigCheckBox {
			configKey: 'googleHideGoalsDesc'
			text: i18n("Hide \"This event was added from Goals in Google Calendar\" description")
		}
	}

	Component.onCompleted: {
		updateNotices()
		if (googleLoginManager.isLoggedIn) {
			googleLoginManager.calendarListChanged()
			googleLoginManager.tasklistListChanged()
		}
	}
}
