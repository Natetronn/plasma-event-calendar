import QtQuick
import org.kde.plasma.plasmoid
import "../Shared.js" as Shared

QtObject {
	id: obj
	property string configKey: ''
	readonly property string configValue: configKey ? Plasmoid.configuration[configKey] : ''
	property var value: null
	property var defaultValue: ({}) // Empty Map

	function serialize() {
		Plasmoid.configuration[configKey] = Shared.base64Encode(JSON.stringify(value))
	}

	function deserialize() {
		value = configValue ? JSON.parse(Shared.base64Decode(configValue)) : defaultValue
	}

	onConfigKeyChanged: deserialize()
	onConfigValueChanged: deserialize()
	onValueChanged: {
		if (value === null) {
			return // 99% of the time this is unintended
		}
		serialize()
	}
}
