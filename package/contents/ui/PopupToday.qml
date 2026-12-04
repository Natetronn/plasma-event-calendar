import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.plasmoid

import "lib"
import "Shared.js" as Shared
import "./weather/WeatherApi.js" as WeatherApi
import "./weather/WeatherFormat.js" as WeatherFormat

// Layout A, "Today First", drawn from its design board: today's date and the current weather in
// a header (with New event, Timer, Settings and Keep Open as icons), the next hours' forecast as a
// strip, then a compact month beside the agenda. The timer takes the strip's place while it's
// toggled on or running.
PopupBase {
	id: popup

	monthView: monthGrid
	agendaView: agendaView
	messageWidget: errorMessageWidget
	// The header and strip show the hourly forecast.
	showMeteogram: Plasmoid.configuration.widgetShowMeteogram

	readonly property bool showWeather: Plasmoid.configuration.widgetShowMeteogram && WeatherApi.weatherIsSetup(Plasmoid.configuration)
	readonly property bool showTimer: Plasmoid.configuration.widgetShowTimer

	readonly property var weatherNow: logic.currentWeatherData
	readonly property var todayForecast: {
		var list = (logic.dailyWeatherData && logic.dailyWeatherData.list) || []
		for (var i = 0; i < list.length; i++) {
			if (Shared.isSameDate(new Date(list[i].dt * 1000), timeModel.currentTime)) {
				return list[i]
			}
		}
		return null
	}

	Layout.minimumWidth: Kirigami.Units.gridUnit * 38
	Layout.preferredWidth: Kirigami.Units.gridUnit * 45
	// Fit the content (header, hourly strip, month beside an agenda of at least 14 grid units)
	// rather than a fixed height that leaves an empty band at the bottom.
	Layout.minimumHeight: Kirigami.Units.gridUnit * 22
	Layout.preferredHeight: mainColumn.implicitHeight

	component HeaderButton: PlasmaComponents3.ToolButton {
		display: PlasmaComponents3.AbstractButton.IconOnly
		PlasmaComponents3.ToolTip.text: text
		PlasmaComponents3.ToolTip.visible: hovered
		PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
	}

	ColumnLayout {
		id: mainColumn
		anchors.fill: parent
		spacing: 0

		// Header: date | weather now | icons
		RowLayout {
			Layout.fillWidth: true
			Layout.leftMargin: Kirigami.Units.gridUnit * 1.3
			Layout.rightMargin: Kirigami.Units.largeSpacing * 2
			Layout.topMargin: Kirigami.Units.largeSpacing * 2
			Layout.bottomMargin: Kirigami.Units.largeSpacing * 1.5
			spacing: Kirigami.Units.gridUnit

			ColumnLayout {
				spacing: 0
				PlasmaComponents3.Label {
					text: Qt.locale().dayName(timeModel.currentTime.getDay(), Locale.LongFormat)
					color: Kirigami.Theme.highlightColor
					font.weight: Font.DemiBold
				}
				PlasmaComponents3.Label {
					text: Qt.formatDate(timeModel.currentTime, i18nc("today's date in the header", "d MMMM"))
					font.pixelSize: Math.round(Kirigami.Theme.defaultFont.pixelSize * 1.9)
					font.weight: Font.DemiBold
				}
			}

			// Date on the left; weather and icons on the right.
			Item {
				Layout.fillWidth: true
			}

			RowLayout {
				visible: popup.showWeather && (!!popup.weatherNow || !!popup.todayForecast)
				spacing: Kirigami.Units.largeSpacing

				FontIcon {
					source: (popup.weatherNow && popup.weatherNow.iconName) || (popup.todayForecast && popup.todayForecast.iconName) || ''
					color: Kirigami.Theme.textColor
					showOutline: Plasmoid.configuration.showOutlines
					height: Kirigami.Units.iconSizes.medium
					Layout.preferredHeight: height
					Layout.preferredWidth: height * 1.3
				}
				ColumnLayout {
					spacing: 0
					PlasmaComponents3.Label {
						text: popup.weatherNow && typeof popup.weatherNow.temp === 'number' ? Math.round(popup.weatherNow.temp) + '°' : ''
						visible: text !== ''
						font.pixelSize: Math.round(Kirigami.Theme.defaultFont.pixelSize * 1.75)
						font.weight: Font.Medium
					}
					PlasmaComponents3.Label {
						text: {
							var parts = []
							var w = popup.weatherNow || popup.todayForecast
							if (w && w.description) {
								parts.push(w.description.charAt(0).toUpperCase() + w.description.slice(1))
							}
							var f = popup.todayForecast
							if (f && f.temp) {
								parts.push(Math.ceil(f.temp.max) + '° / ' + Math.floor(f.temp.min) + '°')
							}
							return parts.join(' · ')
						}
						font: Kirigami.Theme.smallFont
						opacity: 0.65
					}
				}
			}

			RowLayout {
				spacing: 0
				Layout.alignment: Qt.AlignTop

				HeaderButton {
					icon.name: "list-add"
					text: (popup.eventModel ? popup.eventModel.newItemText : i18n("New Event"))
					enabled: (!!popup.eventModel && popup.eventModel.canAddItems)
					onClicked: agendaView.openNewEventForm(monthGrid.currentDate)
				}
				HeaderButton {
					id: timerButton
					visible: popup.showTimer
					icon.name: "chronometer"
					highlighted: clockPopover.visible
					display: timerModel.running || pomodoroModel.running
						? PlasmaComponents3.AbstractButton.TextBesideIcon : PlasmaComponents3.AbstractButton.IconOnly
					text: timerModel.running ? timerModel.formatTimer(timerModel.secondsLeft)
						: pomodoroModel.running ? timerModel.formatTimer(pomodoroModel.secondsLeft)
						: i18n("Clock")
					onClicked: {
						if (clockPopover.visible) {
							clockPopover.close()
						} else if (Date.now() - clockPopover.closedAt > 250) { // a press outside just closed it
							clockPopover.open()
						}
					}
				}
				HeaderButton {
					icon.name: "application-menu"
					text: Plasmoid.internalAction("configure").text
					onClicked: Plasmoid.internalAction("configure").trigger()
				}
				HeaderButton {
					visible: !popup.isDesktop
					icon.name: "window-pin"
					text: i18n("Keep Open")
					checkable: true
					checked: Plasmoid.configuration.pin
					onToggled: Plasmoid.configuration.pin = checked
				}
			}
		}

		// The next hours
		HourlyStrip {
			visible: popup.showWeather && hours.length > 0
			Layout.fillWidth: true
			Layout.leftMargin: Kirigami.Units.gridUnit
			Layout.rightMargin: Kirigami.Units.gridUnit
		}
		WeatherStatus {
			visible: message !== ''
			Layout.fillWidth: true
			Layout.leftMargin: Kirigami.Units.gridUnit
			Layout.rightMargin: Kirigami.Units.gridUnit
		}

		// Month | agenda
		RowLayout {
			Layout.fillWidth: true
			Layout.fillHeight: true
			Layout.preferredHeight: Math.max(monthColumn.implicitHeight, Kirigami.Units.gridUnit * 14)
			Layout.leftMargin: Kirigami.Units.gridUnit
			Layout.rightMargin: Kirigami.Units.gridUnit * 0.5
			Layout.topMargin: Kirigami.Units.largeSpacing * 2
			Layout.bottomMargin: Kirigami.Units.largeSpacing * 2
			spacing: Kirigami.Units.gridUnit * 1.1

			ColumnLayout {
				id: monthColumn
				Layout.preferredWidth: Kirigami.Units.gridUnit * 16
				Layout.maximumWidth: Kirigami.Units.gridUnit * 16
				Layout.fillHeight: true
				spacing: 0

				MonthGrid {
					id: monthGrid
					gridStyle: "today"
					Layout.fillWidth: true
				}
				Item {
					Layout.fillHeight: true
				}
			}

			AgendaView {
				id: agendaView
				agendaStyle: "today"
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
	}

	// Timers, alarms and focus, under the Timer button.
	QQC2.Popup {
		id: clockPopover
		parent: popup
		property double closedAt: 0
		width: Kirigami.Units.gridUnit * 21
		height: Kirigami.Units.gridUnit * 18
		padding: Kirigami.Units.largeSpacing
		closePolicy: QQC2.Popup.CloseOnEscape | QQC2.Popup.CloseOnPressOutside
		onAboutToShow: {
			x = popup.width - width - Kirigami.Units.gridUnit
			y = timerButton.mapToItem(popup, 0, timerButton.height).y + Kirigami.Units.smallSpacing
		}
		onClosed: closedAt = Date.now()

		background: Rectangle {
			radius: Kirigami.Units.cornerRadius * 2
			color: Kirigami.Theme.backgroundColor
			border.width: 1
			border.color: Qt.alpha(Kirigami.Theme.textColor, 0.2)
		}
		contentItem: ClockPanel {}
	}
}
