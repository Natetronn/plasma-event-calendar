import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.plasmoid

import "lib"

// Layout C, "Compact", drawn from its design board: one narrow column with a segmented
// Agenda / Month / Timer switch. The Agenda tab opens with the "Up next" card (next event with a
// countdown, today's weather and its trend), then compact agenda rows. Picking a day on the Month
// tab jumps back to the agenda at that day.
PopupBase {
	id: popup

	monthView: monthGrid
	agendaView: agendaView
	messageWidget: errorMessageWidget
	// The "Up next" card shows the current weather, which comes from the hourly forecast.
	showMeteogram: Plasmoid.configuration.widgetShowMeteogram

	readonly property bool showTimer: Plasmoid.configuration.widgetShowTimer
	property int currentTab: 0

	Layout.minimumWidth: Kirigami.Units.gridUnit * 19
	Layout.preferredWidth: Kirigami.Units.gridUnit * 23
	// Plasma remembers a popup's size across layout changes; cap it so switching from a wider
	// layout doesn't leave this one stretched.
	Layout.maximumWidth: Kirigami.Units.gridUnit * 30
	Layout.minimumHeight: Kirigami.Units.gridUnit * 26
	Layout.preferredHeight: Kirigami.Units.gridUnit * 34

	// Connected in JS: same-object signal handlers have proven unreliable in this Qt6/KF6 build.
	Component.onCompleted: popup.uiUpdated.connect(nextEventCard.refresh)

	Connections {
		target: monthGrid
		function onDateClicked(clickedDate) {
			popup.currentTab = 0
		}
	}

	ColumnLayout {
		anchors.fill: parent
		anchors.margins: Kirigami.Units.largeSpacing * 1.5
		spacing: Kirigami.Units.largeSpacing * 1.5

		// Segmented switch + Settings + Keep Open
		RowLayout {
			Layout.fillWidth: true
			spacing: Kirigami.Units.smallSpacing

			Rectangle {
				Layout.fillWidth: true
				implicitHeight: segments.implicitHeight + 6
				radius: Kirigami.Units.cornerRadius * 1.5
				color: Qt.darker(Kirigami.Theme.backgroundColor, 1.12)
				border.width: 1
				border.color: Qt.alpha(Kirigami.Theme.textColor, 0.08)

				RowLayout {
					id: segments
					anchors.fill: parent
					anchors.margins: 3
					spacing: 2

					Repeater {
						model: [
							{ label: i18n("Agenda"), shown: true },
							{ label: i18n("Month"), shown: true },
							{ label: i18n("Clock"), shown: popup.showTimer },
						]
						delegate: PlasmaComponents3.AbstractButton {
							id: segment
							visible: modelData.shown
							Layout.fillWidth: true
							Layout.preferredWidth: 1
							implicitHeight: Math.round(Kirigami.Units.gridUnit * 1.65)
							readonly property bool selected: popup.currentTab === index
							onClicked: popup.currentTab = index
							Accessible.role: Accessible.PageTab
							Accessible.name: segmentLabel.text

							background: Rectangle {
								radius: Kirigami.Units.cornerRadius
								color: segment.selected ? Qt.alpha(Kirigami.Theme.textColor, 0.1)
									: segment.hovered ? Qt.alpha(Kirigami.Theme.textColor, 0.05) : "transparent"
							}
							contentItem: PlasmaComponents3.Label {
								id: segmentLabel
								text: index === 2 && timerModel.running ? timerModel.formatTimer(timerModel.secondsLeft)
									: index === 2 && pomodoroModel.running ? timerModel.formatTimer(pomodoroModel.secondsLeft)
									: modelData.label
								horizontalAlignment: Text.AlignHCenter
								verticalAlignment: Text.AlignVCenter
								font.weight: segment.selected ? Font.DemiBold : Font.Normal
								opacity: segment.selected ? 1 : 0.65
							}
						}
					}
				}
			}

			PlasmaComponents3.ToolButton {
				icon.name: "application-menu"
				text: Plasmoid.internalAction("configure").text
				display: PlasmaComponents3.AbstractButton.IconOnly
				onClicked: Plasmoid.internalAction("configure").trigger()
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
				checked: Plasmoid.configuration.pin
				onToggled: Plasmoid.configuration.pin = checked
				PlasmaComponents3.ToolTip.text: text
				PlasmaComponents3.ToolTip.visible: hovered
				PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
			}
		}

		StackLayout {
			Layout.fillWidth: true
			Layout.fillHeight: true
			currentIndex: popup.currentTab

			// Agenda
			ColumnLayout {
				spacing: Kirigami.Units.largeSpacing * 1.5

				NextEventCard {
					id: nextEventCard
					Layout.fillWidth: true
				}

				AgendaView {
					id: agendaView
					agendaStyle: "compact"
					Layout.fillWidth: true
					Layout.fillHeight: true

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
					visible: Plasmoid.configuration.widgetShowMeteogram && isSetup && days.length > 0
				}

				WeatherStatus {
					Layout.fillWidth: true
				}
			}

			// Clock: the timers and the alarms
			ClockPage { id: clockPage }
		}

		// Footer: New event + when events were updated
		RowLayout {
			Layout.fillWidth: true
			spacing: Kirigami.Units.smallSpacing

			// "New event" / "New task" on the agenda and month; "Add timer" / "New alarm" on the Clock tab.
			PlasmaComponents3.Button {
				readonly property bool onClock: popup.currentTab === 2
				icon.name: onClock ? clockPage.footerIcon : "list-add"
				text: onClock ? clockPage.footerText : (popup.eventModel ? popup.eventModel.newItemText : i18n("New Event"))
				enabled: onClock || (!!popup.eventModel && popup.eventModel.canAddItems)
				onClicked: {
					if (onClock) {
						clockPage.footerAction()
					} else {
						popup.currentTab = 0
						agendaView.openNewEventForm(monthGrid.currentDate)
					}
				}
			}

			UpdatedLabel {
				Layout.fillWidth: true
				horizontalAlignment: Text.AlignRight
			}
		}
	}
}
