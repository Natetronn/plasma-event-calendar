// Version 6

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import QtQuick.Layouts

RowLayout {
	id: configSound
	property alias label: sfxEnabledCheckBox.text
	property alias sfxEnabledKey: sfxEnabledCheckBox.configKey
	property alias sfxPathKey: sfxPath.configKey

	property alias sfxEnabled: sfxEnabledCheckBox.checked
	property alias sfxPathValue: sfxPath.value
	property alias sfxPathDefaultValue: sfxPath.defaultValue

	// The sound used by the play button. QtMultimedia is loaded only when the button is first
	// pressed (importing it up front crashed some older Plasma 5 systems, issues #84 and #167),
	// so a system without it just can't preview.
	property var sfxTest: null
	property bool sfxTestFailed: false

	function playPreview() {
		try {
			if (!sfxTest) {
				sfxTest = Qt.createQmlObject(
					'import QtQuick\nimport QtMultimedia\nMediaPlayer { audioOutput: AudioOutput {} }',
					configSound, 'SoundPreview')
			}
			if (sfxTest.playbackState === 1) { // already playing: a second press stops it
				sfxTest.stop()
				return
			}
			var path = '' + sfxPath.value
			sfxTest.source = path.indexOf('/') === 0 ? 'file://' + path : path
			sfxTest.play()
		} catch (e) {
			console.log('[eventcalendar] could not preview the sound: ' + e)
			sfxTestFailed = true
		}
	}

	spacing: 0
	ConfigCheckBox {
		id: sfxEnabledCheckBox
	}
	QQC2.Button {
		icon.name: "media-playback-start-symbolic"
		enabled: sfxEnabled && !sfxTestFailed
		onClicked: configSound.playPreview()
	}
	ConfigString {
		id: sfxPath
		enabled: sfxEnabled
		Layout.fillWidth: true
	}
	QQC2.Button {
		icon.name: "folder-symbolic"
		enabled: sfxEnabled
		onClicked: sfxPathDialog.open()

		FileDialog {
			id: sfxPathDialog
			title: i18n("Choose a sound effect")
			currentFolder: 'file:///usr/share/sounds'
			nameFilters: [
				i18n("Sound files (%1)", "*.wav *.mp3 *.oga *.ogg"),
				i18n("All files (%1)", "*"),
			]
			onAccepted: {
				sfxPathValue = selectedFile
			}
		}
	}
}
