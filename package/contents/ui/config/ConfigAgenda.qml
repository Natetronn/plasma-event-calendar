import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

import ".."
import "../lib"

ConfigPage {
	id: page

	HeaderText {
		text: i18n("Text")
	}

	ConfigSection {
		ConfigSpinBox {
			configKey: 'agendaFontSize'
			before: i18n("Font size:")
			suffix: i18n("px")
			after: i18n("(0px = System Settings → Fonts → General)")
		}
	}

	HeaderText {
		text: i18n("Events")
	}

	ConfigSection {
		ConfigCheckBox {
			configKey: 'agendaShowEventDescription'
			text: i18n("Show event descriptions")
		}
		ConfigCheckBox {
			configKey: 'agendaCondensedAllDayEvent'
			text: i18n("Hide the details line under all-day events")
		}
		ConfigCheckBox {
			configKey: 'agendaShowEventHangoutLink'
			text: i18n("Show video call links (Google Meet)")
		}
	}

	ConfigSection {
		ConfigRadioButtonGroup {
			configKey: 'agendaBreakupMultiDayEvents'
			label: i18n("Multi-day events:")
			model: [
				{ value: true, text: i18n("Show on every day") },
				{ value: false, text: i18n("Show on the first day and today") },
			]
		}
	}

	ConfigSection {
		ConfigCheckBox {
			configKey: 'agendaPlaceOverdueTasksOnToday'
			text: i18n("Show overdue tasks under today")
		}
		ConfigCheckBox {
			configKey: 'agendaNewEventRememberCalendar'
			text: i18n("New event form remembers the last calendar used")
		}
	}

	HeaderText {
		text: i18n("Spacing and Colors")
	}

	ConfigSection {
		ConfigSpinBox {
			configKey: 'agendaDaySpacing'
			before: i18n("Between days:")
			suffix: i18n("px")
		}
		ConfigSpinBox {
			configKey: 'agendaEventSpacing'
			before: i18n("Between events:")
			suffix: i18n("px")
		}
	}

	AppletConfig { id: config }
	ConfigSection {
		ConfigColor {
			configKey: 'agendaInProgressColor'
			label: i18n("Event in progress:")
			horizontalAlignment: Text.AlignLeft
			defaultColor: config.agendaInProgressColorDefault
		}
	}
}
