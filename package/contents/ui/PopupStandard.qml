import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

import "lib"
import "./weather/WeatherApi.js" as WeatherApi

// Layout B, "Plasma-native" (the default), drawn from its design board: the month with a 5-day
// forecast underneath on the left, the agenda on the right, and a footer toolbar (Timer, New
// event, when events were updated, Refresh, Settings, Keep Open). The timer shows above the
// agenda while it's toggled on from the footer, or while it's running.
PopupBase {
	id: popup

	monthView: monthGrid
	agendaView: agendaView
	messageWidget: errorMessageWidget

	readonly property int leftColumnWidth: Kirigami.Units.gridUnit * 22
	readonly property int rightColumnWidth: Kirigami.Units.gridUnit * 23
	readonly property bool showForecast: plasmoid.configuration.widgetShowMeteogram
	readonly property bool showTimer: plasmoid.configuration.widgetShowTimer
	readonly property bool timerShown: showTimer && (timerButton.checked || timerModel.running)

	// Plasma remembers a popup's size, even across layout changes, so keep a minimum that
	// never squeezes the month and agenda.
	Layout.minimumWidth: Kirigami.Units.gridUnit * 38
	Layout.preferredWidth: leftColumnWidth + rightColumnWidth
	Layout.minimumHeight: Kirigami.Units.gridUnit * 26
	Layout.preferredHeight: Kirigami.Units.gridUnit * 31

	ColumnLayout {
		anchors.fill: parent
		spacing: 0

		RowLayout {
			Layout.fillWidth: true
			Layout.fillHeight: true
			spacing: 0

			// Month + forecast
			ColumnLayout {
				Layout.preferredWidth: popup.leftColumnWidth
				Layout.maximumWidth: popup.leftColumnWidth
				Layout.fillHeight: true
				Layout.leftMargin: Kirigami.Units.gridUnit
				Layout.rightMargin: Kirigami.Units.largeSpacing * 2
				Layout.topMargin: Kirigami.Units.largeSpacing * 2
				Layout.bottomMargin: Kirigami.Units.largeSpacing * 1.5
				spacing: Kirigami.Units.largeSpacing

				MonthGrid {
					id: monthGrid
					gridStyle: "plasma"
					Layout.fillWidth: true
				}

				Item {
					Layout.fillHeight: true
				}

				ForecastRow {
					Layout.fillWidth: true
					visible: popup.showForecast && isSetup && days.length > 0
				}

				PlasmaComponents3.Label {
					Layout.fillWidth: true
					visible: popup.showForecast && !WeatherApi.weatherIsSetup(plasmoid.configuration)
					text: i18n("Set up the weather (a free API key and your city) on the Weather settings page to see the forecast here.")
					wrapMode: Text.Wrap
					opacity: 0.6
					font: Kirigami.Theme.smallFont
				}
			}

			Kirigami.Separator {
				Layout.fillHeight: true
			}

			// Timer (when shown) + agenda
			ColumnLayout {
				Layout.fillWidth: true
				Layout.fillHeight: true
				Layout.preferredWidth: popup.rightColumnWidth
				spacing: 0

				TimerView {
					visible: popup.timerShown
					Layout.fillWidth: true
					Layout.margins: Kirigami.Units.largeSpacing * 1.5
				}

				Kirigami.Separator {
					visible: popup.timerShown
					Layout.fillWidth: true
				}

				AgendaView {
					id: agendaView
					agendaStyle: "plasma"
					Layout.fillWidth: true
					Layout.fillHeight: true
					Layout.leftMargin: Kirigami.Units.gridUnit
					Layout.topMargin: Kirigami.Units.largeSpacing * 1.5

					MessageWidget {
						id: errorMessageWidget
						anchors.left: parent.left
						anchors.right: parent.right
						anchors.bottom: parent.bottom
						anchors.margins: Kirigami.Units.smallSpacing
						text: logic.currentErrorMessage
					}
				}
			}
		}

		// Footer toolbar, on a slightly darker strip.
		Rectangle {
			Layout.fillWidth: true
			implicitHeight: footer.implicitHeight + Kirigami.Units.smallSpacing * 2
			color: Qt.darker(Kirigami.Theme.backgroundColor, 1.12)

			Kirigami.Separator {
				anchors.left: parent.left
				anchors.right: parent.right
				anchors.top: parent.top
			}

			RowLayout {
				id: footer
				anchors.fill: parent
				anchors.leftMargin: Kirigami.Units.largeSpacing
				anchors.rightMargin: Kirigami.Units.largeSpacing
				spacing: Kirigami.Units.smallSpacing

				PlasmaComponents3.ToolButton {
					id: timerButton
					visible: popup.showTimer
					checkable: true
					icon.name: "chronometer"
					text: timerModel.running ? timerModel.formatTimer(timerModel.secondsLeft) : i18n("Timer")
				}

				PlasmaComponents3.ToolButton {
					icon.name: "list-add"
					text: i18n("New event")
					onClicked: agendaView.openNewEventForm(monthGrid.currentDate)
				}

				UpdatedLabel {
					Layout.fillWidth: true
					horizontalAlignment: Text.AlignRight
					Layout.rightMargin: Kirigami.Units.smallSpacing
				}

				PlasmaComponents3.ToolButton {
					icon.name: "view-refresh"
					text: i18n("Refresh")
					display: PlasmaComponents3.AbstractButton.IconOnly
					onClicked: logic.update()
					PlasmaComponents3.ToolTip.text: text
					PlasmaComponents3.ToolTip.visible: hovered
					PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
				}

				PlasmaComponents3.ToolButton {
					icon.name: "application-menu"
					text: plasmoid.internalAction("configure").text
					display: PlasmaComponents3.AbstractButton.IconOnly
					onClicked: plasmoid.internalAction("configure").trigger()
					PlasmaComponents3.ToolTip.text: text
					PlasmaComponents3.ToolTip.visible: hovered
					PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
				}

				PlasmaComponents3.ToolButton {
					visible: !popup.isDesktop
					icon.name: "window-pin"
					text: i18n("Keep Open")
					display: PlasmaComponents3.AbstractButton.IconOnly
					checkable: true
					checked: plasmoid.configuration.pin
					onToggled: plasmoid.configuration.pin = checked
					PlasmaComponents3.ToolTip.text: text
					PlasmaComponents3.ToolTip.visible: hovered
					PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
				}
			}
		}
	}
}
