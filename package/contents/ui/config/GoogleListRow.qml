import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// One Google calendar or task list on the Google Calendar settings page: a tick to show it in
// the widget, and a name that can be changed for this widget only (Google isn't changed).
RowLayout {
	id: row

	property string name // The name shown: one given here, else Google's
	property string googleName
	property color backgroundColor
	property bool checked
	property bool isReadOnly

	signal toggled(bool checked)
	signal renamed(string label) // '' to go back to Google's name

	property bool editing: false

	spacing: Kirigami.Units.smallSpacing

	function startEditing() {
		nameField.text = row.name
		row.editing = true
		nameField.forceActiveFocus()
		nameField.selectAll()
	}
	function finishEditing() {
		if (!row.editing) {
			return
		}
		row.editing = false
		var label = nameField.text.trim()
		if (label === row.googleName) {
			label = ''
		}
		if ((label || row.googleName) !== row.name) {
			row.renamed(label)
		}
	}

	QQC2.CheckBox {
		id: checkBox
		checked: row.checked
		onClicked: row.toggled(checked)
		Accessible.name: row.name
	}

	Rectangle {
		Layout.preferredWidth: nameLabel.implicitHeight
		Layout.preferredHeight: nameLabel.implicitHeight
		color: row.backgroundColor
	}

	QQC2.Label {
		id: nameLabel
		visible: !row.editing
		text: row.name

		TapHandler {
			onTapped: {
				checkBox.toggle()
				row.toggled(checkBox.checked)
			}
		}
	}

	// Google's name, dimmed, when a different one was given here.
	QQC2.Label {
		visible: !row.editing && row.name !== row.googleName
		text: row.googleName
		opacity: 0.6
	}

	QQC2.TextField {
		id: nameField
		visible: row.editing
		Layout.preferredWidth: Kirigami.Units.gridUnit * 14
		placeholderText: row.googleName
		onAccepted: row.finishEditing()
		onActiveFocusChanged: {
			if (!activeFocus) {
				row.finishEditing()
			}
		}
		Keys.onEscapePressed: row.editing = false
	}

	LockIcon {
		Layout.preferredWidth: nameLabel.implicitHeight
		Layout.preferredHeight: nameLabel.implicitHeight
		visible: row.isReadOnly
	}

	QQC2.ToolButton {
		icon.name: row.editing ? "dialog-ok-apply" : "edit-rename"
		display: QQC2.AbstractButton.IconOnly
		// Leave the focus in the name box, so a click here finishes the edit instead of the
		// box's lost focus finishing it and the click starting a new one.
		focusPolicy: Qt.NoFocus
		text: i18n("Rename")
		QQC2.ToolTip.text: i18n("Change the name shown in this widget. Google keeps its own name. Leave the box empty to use Google's name again.")
		QQC2.ToolTip.visible: hovered
		QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
		onClicked: row.editing ? row.finishEditing() : row.startEditing()
	}
}
