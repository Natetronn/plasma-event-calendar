.pragma library

// The settings page an item sits on (ConfigPage.qml), or null. Controls stage their changes on
// it, and Plasma's Apply / OK button writes them to the widget's config.
function findPage(item) {
	var p = item
	while (p) {
		if (p.isConfigPage) {
			return p
		}
		p = p.parent
	}
	return null
}

function same(a, b) {
	return JSON.stringify(a) === JSON.stringify(b)
}
