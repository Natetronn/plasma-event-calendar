.pragma library

.import "../lib/Requests.js" as Requests

// Needs the user's own free API key (none is bundled) and a city.
function weatherIsSetup(config) {
	return !!config.openWeatherMapAppId && !!config.openWeatherMapCityId
}

function openOpenWeatherMapCityUrl(cityId) {
	var url = 'https://openweathermap.org/city/'
	url += cityId
	Qt.openUrlExternally(url)
}

function fetchHourlyWeatherForecast(args, callback) {
	if (!args.appId) return callback('OpenWeatherMap AppId not set')
	if (!args.cityId) return callback('OpenWeatherMap CityId not set')

	// return testRateLimitError(callback)

	var url = 'https://api.openweathermap.org/data/2.5/'
	url += 'forecast?id=' + args.cityId
	url += '&units=' + (args.units || 'metric')
	url += '&appid=' + args.appId
	Requests.getJSON(url, callback)
}

// OpenWeatherMap's 16-day daily forecast (/forecast/daily) isn't on the free plan: a free key
// gets "401 Invalid API key" there. Build each day from the free 5-day / 3-hour forecast instead:
// the day's lowest and highest temperatures, and the weather around midday.
function dailyFromThreeHourly(data) {
	var byDay = {}
	var order = []
	for (var i = 0; i < data.list.length; i++) {
		var item = data.list[i]
		var d = new Date(item.dt * 1000)
		var key = d.getFullYear() + '-' + d.getMonth() + '-' + d.getDate()
		if (!byDay[key]) {
			byDay[key] = []
			order.push(key)
		}
		byDay[key].push(item)
	}
	function nearest(items, hour) {
		var best = items[0]
		for (var i = 1; i < items.length; i++) {
			if (Math.abs(new Date(items[i].dt * 1000).getHours() - hour) < Math.abs(new Date(best.dt * 1000).getHours() - hour)) {
				best = items[i]
			}
		}
		return best
	}
	var list = []
	for (var j = 0; j < order.length; j++) {
		var items = byDay[order[j]]
		var min = Infinity
		var max = -Infinity
		for (var k = 0; k < items.length; k++) {
			min = Math.min(min, items[k].main.temp_min, items[k].main.temp)
			max = Math.max(max, items[k].main.temp_max, items[k].main.temp)
		}
		var midday = nearest(items, 13)
		list.push({
			dt: midday.dt,
			temp: {
				min: min,
				max: max,
				morn: nearest(items, 9).main.temp,
				day: midday.main.temp,
				eve: nearest(items, 18).main.temp,
				night: nearest(items, 22).main.temp,
			},
			weather: midday.weather,
		})
	}
	return { list: list }
}

// https://openweathermap.org/weather-conditions
var weatherIconMap = {
	'01d': 'weather-clear',
	'02d': 'weather-few-clouds',
	'03d': 'weather-clouds',
	'04d': 'weather-overcast',
	'09d': 'weather-showers-scattered',
	'10d': 'weather-showers',
	'11d': 'weather-storm',
	'13d': 'weather-snow',
	'50d': 'weather-fog',
	'01n': 'weather-clear-night',
	'02n': 'weather-few-clouds-night',
	'03n': 'weather-clouds-night',
	'04n': 'weather-overcast',
	'09n': 'weather-showers-scattered-night',
	'10n': 'weather-showers-night',
	'11n': 'weather-storm-night',
	'13n': 'weather-snow',
	'50n': 'weather-fog',
}

function parseDailyData(weatherData) {
	for (var j = 0; j < weatherData.list.length; j++) {
		var forecastItem = weatherData.list[j]

		forecastItem.iconName = weatherIconMap[forecastItem.weather[0].icon]
		forecastItem.text = forecastItem.weather[0].main
		forecastItem.description = forecastItem.weather[0].description
	}

	return weatherData
}

function parseHourlyData(weatherData) {
	for (var j = 0; j < weatherData.list.length; j++) {
		var forecastItem = weatherData.list[j]
		
		forecastItem.temp = forecastItem.main.temp
		forecastItem.iconName = weatherIconMap[forecastItem.weather[0].icon]
		// forecastItem.text = forecastItem.weather[0].main
		forecastItem.description = forecastItem.weather[0].description

		var rain = forecastItem.rain && forecastItem.rain['3h'] || 0
		var snow = forecastItem.snow && forecastItem.snow['3h'] || 0
		var mm = rain + snow
		forecastItem.precipitation = mm
	}

	return weatherData
}

function handleError(funcName, callback, err, data, xhr) {
	console.error('[eventcalendar]', funcName + '.err', err, xhr && xhr.status, data)
	return callback(err, data, xhr)
}

function updateDailyWeather(config, callback) {
	// Built from the free 3-hour forecast (see dailyFromThreeHourly).
	fetchHourlyWeatherForecast({
		appId: config.openWeatherMapAppId,
		cityId: config.openWeatherMapCityId,
		units: config.weatherUnits,
	}, function(err, data, xhr) {
		if (err) return handleError('OpenWeatherMap.updateDailyWeather', callback, err, data, xhr)

		data = parseDailyData(dailyFromThreeHourly(data))

		callback(err, data, xhr)
	})
}

function updateHourlyWeather(config, callback) {
	// console.debug('OpenWeatherMap.fetchHourlyWeatherForecast')
	fetchHourlyWeatherForecast({
		appId: config.openWeatherMapAppId,
		cityId: config.openWeatherMapCityId,
		units: config.weatherUnits,
	}, function(err, data, xhr) {
		if (err) return handleError('updateHourlyWeather', callback, err, data, xhr)
		// console.debug('OpenWeatherMap.fetchHourlyWeatherForecast.response')
		// console.debug('OpenWeatherMap.fetchHourlyWeatherForecast.response', data)

		data = parseHourlyData(data)

		callback(err, data, xhr)
	})
}

//--- Tests
function testRateLimitError(callback) {
	var err = 'HTTP Error 429: '
	var data = {
		"cod":429,
		"message": "Your account is temporary blocked due to exceeding of requests limitation of your subscription type. Please choose the proper subscription http://openweathermap.org/price"
	}
	var xhr = { status: 429 }
	return callback(err, data, xhr)
}
