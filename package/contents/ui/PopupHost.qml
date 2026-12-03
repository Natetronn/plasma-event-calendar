import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid

// The widget's full representation. Plasma creates it once, so instead of swapping Plasma's
// fullRepresentation component (which isn't rebuilt when the setting changes), this loads the
// chosen layout (PopupStandard / PopupToday / PopupCompact) and swaps it live when popupLayout
// changes.
// It passes on the calls main.qml and Logic.qml make on "the popup", and takes its size limits
// from whichever layout is loaded.
Item {
	id: host

	property var eventModel
	property var agendaModel

	readonly property Item popup: layoutLoader.item

	// Logic.qml only fetches the hourly forecast while the loaded layout wants it.
	readonly property bool showMeteogram: popup ? popup.showMeteogram : false

	Layout.minimumWidth: popup ? popup.Layout.minimumWidth : 0
	Layout.preferredWidth: popup ? popup.Layout.preferredWidth : -1
	Layout.maximumWidth: popup ? popup.Layout.maximumWidth : Infinity
	Layout.minimumHeight: popup ? popup.Layout.minimumHeight : 0
	Layout.preferredHeight: popup ? popup.Layout.preferredHeight : -1
	Layout.maximumHeight: popup ? popup.Layout.maximumHeight : Infinity

	function updateUI() { if (popup) popup.updateUI() }
	function deferredUpdateUI() { if (popup) popup.deferredUpdateUI() }
	function updateMeteogram() { if (popup) popup.updateMeteogram() }
	function updateToday() { if (popup) popup.updateToday() }
	function showError(msg) { if (popup) popup.showError(msg) }
	function clearError() { if (popup) popup.clearError() }

	Loader {
		id: layoutLoader
		anchors.fill: parent
		sourceComponent: {
			switch (Plasmoid.configuration.popupLayout) {
				case 'compact':
					return compactComponent
				case 'today':
					return todayComponent
				default:
					return standardComponent
			}
		}

		onLoaded: {
			// A freshly loaded layout starts empty: fill it from what's already been fetched.
			item.updateToday()
			item.updateUI()
			item.updateMeteogram()
			if (item.showMeteogram && logic.hourlyWeatherData.list.length === 0) {
				logic.updateHourlyWeather()
			}
			if (logic.currentErrorMessage) {
				item.showError(logic.currentErrorMessage)
			}
		}
	}

	Component {
		id: standardComponent
		PopupStandard {
			eventModel: host.eventModel
			agendaModel: host.agendaModel
		}
	}

	Component {
		id: todayComponent
		PopupToday {
			eventModel: host.eventModel
			agendaModel: host.agendaModel
		}
	}

	Component {
		id: compactComponent
		PopupCompact {
			eventModel: host.eventModel
			agendaModel: host.agendaModel
		}
	}
}
