import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

import "lib"

// The "Compact" layout: one narrow column with Agenda / Month / Timer tabs. The Agenda tab opens
// with an "Up next" card (next event and today's weather). Picking a day on the Month tab jumps
// back to the agenda at that day.
PopupBase {
	id: popup

	monthView: monthView
	agendaView: agendaView
	messageWidget: errorMessageWidget
	// The "Up next" card shows the current weather, which comes from the hourly forecast.
	showMeteogram: plasmoid.configuration.widgetShowMeteogram

	readonly property bool showTimer: plasmoid.configuration.widgetShowTimer

	Layout.minimumWidth: Kirigami.Units.gridUnit * 18
	Layout.preferredWidth: Kirigami.Units.gridUnit * 22
	// Plasma remembers a popup's size across layout changes; cap it so switching from a wider
	// layout doesn't leave the compact one stretched.
	Layout.maximumWidth: Kirigami.Units.gridUnit * 30
	Layout.minimumHeight: Kirigami.Units.gridUnit * 24
	Layout.preferredHeight: Kirigami.Units.gridUnit * 34

	// Connected in JS: same-object signal handlers have proven unreliable in this Qt6/KF6 build.
	Component.onCompleted: popup.uiUpdated.connect(nextEventCard.refresh)

	Connections {
		target: monthView
		function onDateClicked(clickedDate) {
			tabBar.currentIndex = 0
		}
	}

	ColumnLayout {
		anchors.fill: parent
		spacing: 0

		RowLayout {
			Layout.fillWidth: true
			Layout.margins: Kirigami.Units.smallSpacing
			spacing: Kirigami.Units.smallSpacing

			PlasmaComponents3.TabBar {
				id: tabBar
				Layout.fillWidth: true

				PlasmaComponents3.TabButton {
					text: i18n("Agenda")
					icon.name: "view-calendar-agenda"
				}
				PlasmaComponents3.TabButton {
					text: i18n("Month")
					icon.name: "view-calendar-month"
				}
				PlasmaComponents3.TabButton {
					visible: popup.showTimer
					text: timerModel.running ? timerModel.formatTimer(timerModel.secondsLeft) : i18n("Timer")
					icon.name: "chronometer"
				}
			}

			PlasmaComponents3.ToolButton {
				icon.name: "configure"
				text: plasmoid.internalAction("configure").text // "Configure Plasma Event Calendar…"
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

		StackLayout {
			Layout.fillWidth: true
			Layout.fillHeight: true
			currentIndex: tabBar.currentIndex

			// Agenda
			ColumnLayout {
				spacing: Kirigami.Units.largeSpacing

				NextEventCard {
					id: nextEventCard
					Layout.fillWidth: true
					Layout.leftMargin: Kirigami.Units.largeSpacing
					Layout.rightMargin: Kirigami.Units.largeSpacing
					Layout.topMargin: Kirigami.Units.smallSpacing
				}

				AgendaView {
					id: agendaView
					Layout.fillWidth: true
					Layout.fillHeight: true
					Layout.leftMargin: Kirigami.Units.smallSpacing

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

			// Month
			ColumnLayout {
				spacing: Kirigami.Units.largeSpacing

				MonthView {
					id: monthView
					Layout.fillWidth: true
					Layout.fillHeight: true
					Layout.margins: Kirigami.Units.largeSpacing
					Layout.bottomMargin: 0
					borderOpacity: plasmoid.configuration.monthShowBorder ? 0.25 : 0
					showWeekNumbers: plasmoid.configuration.monthShowWeekNumbers
					highlightCurrentDayWeek: plasmoid.configuration.monthHighlightCurrentDayWeek
				}

				ForecastRow {
					Layout.fillWidth: true
					Layout.leftMargin: Kirigami.Units.largeSpacing
					Layout.rightMargin: Kirigami.Units.largeSpacing
					Layout.bottomMargin: Kirigami.Units.largeSpacing
					visible: plasmoid.configuration.widgetShowMeteogram && isSetup && days.length > 0
				}
			}

			// Timer
			ColumnLayout {
				TimerView {
					Layout.fillWidth: true
					Layout.margins: Kirigami.Units.largeSpacing
				}
				Item {
					Layout.fillHeight: true
				}
			}
		}

		Kirigami.Separator {
			Layout.fillWidth: true
		}

		RowLayout {
			Layout.fillWidth: true
			Layout.margins: Kirigami.Units.smallSpacing
			spacing: Kirigami.Units.smallSpacing

			PlasmaComponents3.ToolButton {
				icon.name: "list-add"
				text: i18n("New event")
				onClicked: {
					tabBar.currentIndex = 0
					agendaView.openNewEventForm(monthView.currentDate)
				}
			}

			Item {
				Layout.fillWidth: true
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
		}
	}
}
