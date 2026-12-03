// Wind and rain as text, for the forecast tooltips and the rain labels. Plain JS (not a
// library) so that i18n() is available.

// OpenWeatherMap gives wind in m/s for metric and mph for imperial; show km/h or mph.
function windSpeed(speed, units) {
	if (typeof speed !== 'number') {
		return ''
	}
	if (units === 'imperial') {
		return i18nc("wind speed, miles per hour", "%1 mph", Math.round(speed))
	}
	return i18nc("wind speed, kilometres per hour", "%1 km/h", Math.round(speed * 3.6))
}

// `deg` is where the wind blows from, so the arrow points the opposite way.
var arrows = ['↓', '↙', '←', '↖', '↑', '↗', '→', '↘']
function compass(deg) {
	var i = Math.round((((deg % 360) + 360) % 360) / 45) % 8
	return [
		i18nc("compass direction, north", "N"),
		i18nc("compass direction, north-east", "NE"),
		i18nc("compass direction, east", "E"),
		i18nc("compass direction, south-east", "SE"),
		i18nc("compass direction, south", "S"),
		i18nc("compass direction, south-west", "SW"),
		i18nc("compass direction, west", "W"),
		i18nc("compass direction, north-west", "NW"),
	][i]
}
function windArrow(deg) {
	var i = Math.round((((deg % 360) + 360) % 360) / 45) % 8
	return arrows[i]
}

// "↘ NW 14 km/h, gusts 25 km/h", or '' when the provider gave no wind.
function windText(item, units) {
	if (!item || typeof item.windSpeed !== 'number') {
		return ''
	}
	var text = windSpeed(item.windSpeed, units)
	if (typeof item.windDeg === 'number') {
		text = windArrow(item.windDeg) + ' ' + compass(item.windDeg) + ' ' + text
	}
	if (typeof item.windGust === 'number' && item.windGust > item.windSpeed * 1.2) {
		text = i18nc("wind with gusts, e.g. '↘ NW 14 km/h, gusts 25 km/h'", "%1, gusts %2", text, windSpeed(item.windGust, units))
	}
	return text
}

// Rain as a depth (mm, or inches on imperial) or, for Environment Canada, a chance in percent.
function rainText(amount, units, rainUnits) {
	if (rainUnits === '%') {
		return i18nc("chance of rain", "%1%", Math.round(amount))
	}
	if (units === 'imperial') {
		return i18nc("rain amount in inches", "%1 in", Math.round(amount / 25.4 * 100) / 100)
	}
	return i18nc("rain amount in millimetres", "%1 mm", Math.round(amount * 10) / 10)
}
