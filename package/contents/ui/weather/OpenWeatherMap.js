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

// The daily and hourly updates both read the same 5-day / 3-hour forecast, so they share one
// request: callers within a minute of each other get the same response (each gets its own copy,
// since both parse it in place).
var forecastCache = { url: '', at: 0, data: null }
var forecastWaiting = { url: '', callbacks: [] }

function fetchHourlyWeatherForecast(args, callback) {
	if (!args.appId) return callback('OpenWeatherMap AppId not set')
	if (!args.cityId) return callback('OpenWeatherMap CityId not set')

	// return testRateLimitError(callback)

	var url = 'https://api.openweathermap.org/data/2.5/'
	url += 'forecast?id=' + args.cityId
	url += '&units=' + (args.units || 'metric')
	url += '&appid=' + args.appId

	if (forecastCache.url === url && forecastCache.data && Date.now() - forecastCache.at < 60000) {
		return callback(null, JSON.parse(JSON.stringify(forecastCache.data)), null)
	}
	if (forecastWaiting.url === url && forecastWaiting.callbacks.length > 0) {
		forecastWaiting.callbacks.push(callback)
		return
	}
	forecastWaiting = { url: url, callbacks: [callback] }
	Requests.getJSON(url, function(err, data, xhr) {
		var callbacks = forecastWaiting.callbacks
		forecastWaiting = { url: '', callbacks: [] }
		if (!err && data) {
			forecastCache = { url: url, at: Date.now(), data: data }
		}
		for (var i = 0; i < callbacks.length; i++) {
			callbacks[i](err, (!err && data) ? JSON.parse(JSON.stringify(data)) : data, xhr)
		}
	})
}

// OpenWeatherMap's 16-day daily forecast (/forecast/daily) isn't on the free plan: a free key
// gets "401 Invalid API key" there. Build each day from the free 5-day / 3-hour forecast instead:
// the day's lowest and highest temperatures, and the weather around midday.
function dayKey(d) {
	return d.getFullYear() + '-' + d.getMonth() + '-' + d.getDate()
}

// The forecast only lists hours still to come, so late in the day "today" would show just the
// evening's range. `seen` ({day, units, min, max}, what earlier forecasts said about today) is
// folded in, and the result is returned updated for the caller to keep.
function dailyFromThreeHourly(data, seen, units) {
	var byDay = {}
	var order = []
	for (var i = 0; i < data.list.length; i++) {
		var item = data.list[i]
		var d = new Date(item.dt * 1000)
		var key = dayKey(d)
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
	var todayKey = dayKey(new Date())
	var todayRange = null
	for (var j = 0; j < order.length; j++) {
		var items = byDay[order[j]]
		var min = Infinity
		var max = -Infinity
		for (var k = 0; k < items.length; k++) {
			min = Math.min(min, items[k].main.temp_min, items[k].main.temp)
			max = Math.max(max, items[k].main.temp_max, items[k].main.temp)
		}
		if (order[j] === todayKey) {
			if (seen && seen.day === todayKey && seen.units === units) {
				min = Math.min(min, seen.min)
				max = Math.max(max, seen.max)
			}
			todayRange = { day: todayKey, units: units, min: min, max: max }
		}
		var midday = nearest(items, 13)
		var gust = 0
		for (var g = 0; g < items.length; g++) {
			gust = Math.max(gust, (items[g].wind && items[g].wind.gust) || 0)
		}
		list.push({
			dt: midday.dt,
			windSpeed: midday.wind && midday.wind.speed,
			windDeg: midday.wind && midday.wind.deg,
			windGust: gust || undefined,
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
	return { list: list, todayRange: todayRange }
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

		if (forecastItem.wind) {
			forecastItem.windSpeed = forecastItem.wind.speed
			forecastItem.windDeg = forecastItem.wind.deg
			forecastItem.windGust = forecastItem.wind.gust
		}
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

		var seen = null
		try {
			seen = config.weatherTodayRange ? JSON.parse(config.weatherTodayRange) : null
		} catch (e) {
			seen = null
		}
		var daily = dailyFromThreeHourly(data, seen, config.weatherUnits)
		if (daily.todayRange) {
			config.weatherTodayRange = JSON.stringify(daily.todayRange)
		}
		data = parseDailyData({ list: daily.list })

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
