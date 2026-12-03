.pragma library

// Made-up forecast for the hidden sample mode (debugSampleEvents), so screenshots show weather
// without a network connection or anyone's API key. Same shape as OpenWeatherMap.js's parsed data.

function day(n, hour) {
	var now = new Date()
	return new Date(now.getFullYear(), now.getMonth(), now.getDate() + n, hour || 12, 0, 0)
}

function dailyData() {
	var days = [
		{ icon: 'weather-showers', text: 'Rain', description: 'light rain', min: 10, max: 18 },
		{ icon: 'weather-showers-scattered', text: 'Rain', description: 'scattered showers', min: 7, max: 15 },
		{ icon: 'weather-clear', text: 'Clear', description: 'sunny', min: 7, max: 14 },
		{ icon: 'weather-few-clouds', text: 'Clouds', description: 'a few clouds', min: 6, max: 13 },
		{ icon: 'weather-clouds', text: 'Clouds', description: 'cloudy', min: 5, max: 12 },
		{ icon: 'weather-clear', text: 'Clear', description: 'sunny', min: 4, max: 11 },
		{ icon: 'weather-showers', text: 'Rain', description: 'rain', min: 6, max: 12 },
	]
	var list = []
	for (var i = 0; i < days.length; i++) {
		var d = days[i]
		list.push({
			dt: Math.floor(day(i).getTime() / 1000),
			temp: { min: d.min, max: d.max, morn: d.min + 1, day: d.max, eve: d.max - 2, night: d.min },
			iconName: d.icon,
			text: d.text,
			description: d.description,
			notes: '',
		})
	}
	return { list: list }
}

function hourlyData() {
	var now = new Date()
	var start = new Date(now.getFullYear(), now.getMonth(), now.getDate(), now.getHours(), 0, 0)
	var temps = [12, 12, 11, 11, 11, 12, 13, 14, 15, 16, 17, 18]
	var rain = [0.8, 0.4, 0.7, 0, 0, 0, 0.2, 1.5, 2, 0.6, 0, 0] // mm, like the design board
	var list = []
	for (var i = 0; i < temps.length; i++) {
		list.push({
			dt: Math.floor(start.getTime() / 1000) + i * 3600,
			temp: temps[i],
			iconName: rain[i] > 0 ? 'weather-showers' : (i === temps.length - 1 ? 'weather-clear' : 'weather-clouds'),
			description: rain[i] > 0 ? 'light rain' : 'cloudy',
			precipitation: rain[i],
			windSpeed: 3 + (i % 4) * 0.8, // m/s
			windDeg: 290 - i * 6,
			windGust: i % 3 === 0 ? 7.5 : undefined,
		})
	}
	return { list: list }
}
