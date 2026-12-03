import QtQuick
import org.kde.plasma.plasmoid

import "Cfg.js" as Cfg

// What a settings control uses to read and write its config key: the value shown includes
// changes not applied yet, and writing only stages the change until Apply or OK.
QtObject {
	id: binding

	property Item owner: null
	property string key: ''
	property var page: null

	readonly property var value: !key ? undefined : (page ? page.cfgGet(key) : Plasmoid.configuration[key])

	function write(newValue) {
		if (!key) {
			return
		}
		if (page) {
			page.cfgSet(key, newValue)
		} else {
			Plasmoid.configuration[key] = newValue
		}
	}

	Component.onCompleted: page = Cfg.findPage(owner)
}
