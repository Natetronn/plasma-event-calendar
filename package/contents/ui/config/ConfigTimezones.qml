import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

import org.kde.kitemmodels as KItemModels
import org.kde.plasma.workspace.timezoneselector as Workspace
import org.kde.plasma.plasmoid

import ".."
import "../lib"

// Plasma 6 removed org.kde.plasma.private.digitalclock's TimeZoneModel/TimeZoneFilterProxy,
// so this is rebuilt on top of Workspace.TimeZoneUtils.availableTimeZoneIds(), the only public
// P6 API for listing IANA time zone ids.
// A list page like Plasma's own Holidays page: search in the header, the list, and the display
// option in the footer.
KCM.ScrollViewKCM {
	id: page

	header: ColumnLayout {
		spacing: Kirigami.Units.smallSpacing

		MessageWidget {
			id: messageWidget
			Layout.fillWidth: true
		}

		Kirigami.SearchField {
			id: filter
			Layout.fillWidth: true
			placeholderText: i18n("Search time zones…")
			onTextChanged: filteredTimeZoneListModel.invalidateFilter()
		}
	}

	ListModel { id: timeZoneListModel }

	function splitTimeZoneId(tzid) {
		var parts = tzid.split('/')
		var city = parts[parts.length - 1].replace(/_/g, ' ')
		var region = parts.slice(0, parts.length - 1).join('/').replace(/_/g, ' ')
		return { city: city, region: region }
	}

	function isSelected(tzid) {
		return Plasmoid.configuration.selectedTimeZones.indexOf(tzid) >= 0
	}

	function rebuildTimeZoneListModel() {
		timeZoneListModel.clear()
		timeZoneListModel.append({
			tzid: 'Local',
			city: i18n("Local"),
			region: '',
			comment: i18n("System time zone"),
			checked: isSelected('Local'),
		})
		var tzids = Workspace.TimeZoneUtils.availableTimeZoneIds()
		for (var i = 0; i < tzids.length; i++) {
			var tzid = '' + tzids[i]
			var parts = splitTimeZoneId(tzid)
			timeZoneListModel.append({
				tzid: tzid,
				city: parts.city,
				region: parts.region,
				comment: tzid,
				checked: isSelected(tzid),
			})
		}
	}
	Component.onCompleted: rebuildTimeZoneListModel()

	function setChecked(tzid, checked) {
		if (!checked && tzid === 'Local') {
			messageWidget.warn(i18n("Cannot deselect Local time from the tooltip"))
			return
		}
		var selected = Plasmoid.configuration.selectedTimeZones.slice()
		var idx = selected.indexOf(tzid)
		if (checked && idx === -1) {
			selected.push(tzid)
		} else if (!checked && idx >= 0) {
			selected.splice(idx, 1)
		}
		Plasmoid.configuration.selectedTimeZones = selected

		for (var i = 0; i < timeZoneListModel.count; i++) {
			if (timeZoneListModel.get(i).tzid === tzid) {
				timeZoneListModel.setProperty(i, 'checked', checked)
				break
			}
		}
	}

	KItemModels.KSortFilterProxyModel {
		id: filteredTimeZoneListModel
		sourceModel: timeZoneListModel
		filterRowCallback: function(sourceRow, sourceParent) {
			if (!filter.text) return true
			var item = timeZoneListModel.get(sourceRow)
			var needle = filter.text.toLowerCase()
			return item.city.toLowerCase().indexOf(needle) >= 0
				|| item.region.toLowerCase().indexOf(needle) >= 0
				|| item.tzid.toLowerCase().indexOf(needle) >= 0
		}
	}

	view: ListView {
		id: timeZoneView
		model: filteredTimeZoneListModel
		clip: true
		reuseItems: true

		delegate: QQC2.ItemDelegate {
			id: tzDelegate
			width: timeZoneView.width
			// Clicking anywhere on the row toggles it (toggle() doesn't emit the checkbox's toggled()).
			onClicked: {
				checkBox.toggle()
				setChecked(model.tzid, checkBox.checked)
			}

			contentItem: RowLayout {
				spacing: Kirigami.Units.largeSpacing

				QQC2.CheckBox {
					id: checkBox
					checked: model.checked
					activeFocusOnTab: false // only let the ListView as a whole get focus
					onToggled: setChecked(model.tzid, checked)
				}
				ColumnLayout {
					Layout.fillWidth: true
					spacing: 0

					QQC2.Label {
						Layout.fillWidth: true
						text: model.city
						elide: Text.ElideRight
					}
					QQC2.Label {
						Layout.fillWidth: true
						text: model.region ? model.region + " · " + model.comment : model.comment
						elide: Text.ElideRight
						font: Kirigami.Theme.smallFont
						color: Kirigami.Theme.disabledTextColor
					}
				}
			}
		}
	}

	QQC2.ButtonGroup { id: timezoneDisplayType }

	footer: RowLayout {
		spacing: Kirigami.Units.largeSpacing

		QQC2.Label {
			text: i18n("Show time zones in the tooltip as:")
		}

		QQC2.RadioButton {
			id: timezoneCityRadio
			text: i18n("City")
			QQC2.ButtonGroup.group: timezoneDisplayType
			checked: !Plasmoid.configuration.displayTimezoneAsCode
			onClicked: Plasmoid.configuration.displayTimezoneAsCode = false
		}

		QQC2.RadioButton {
			id: timezoneCodeRadio
			text: i18n("Abbreviation (eg. PST)")
			QQC2.ButtonGroup.group: timezoneDisplayType
			checked: Plasmoid.configuration.displayTimezoneAsCode
			onClicked: Plasmoid.configuration.displayTimezoneAsCode = true
		}

		Item { Layout.fillWidth: true }
	}
}
