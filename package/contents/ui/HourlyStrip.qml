import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.plasmoid

import "LocaleFuncs.js" as LocaleFuncs
import "./weather/WeatherFormat.js" as WeatherFormat
import "./weather/WeatherApi.js" as WeatherApi

// Layout A's hourly forecast strip, drawn from its design board: a rounded card with one column
// per forecast step (12 at most): the time, an icon, the temperature, and a rain bar with the
// amount when rain is expected. The temperatures sit on a smooth curve that shows the trend, and
// a line of daily highs and lows is under the columns. Hovering a column adds the wind.
Rectangle {
	id: strip

	property int maxColumns: 12
	readonly property var hours: ((logic.hourlyWeatherData && logic.hourlyWeatherData.list) || []).slice(0, maxColumns)
	// Environment Canada gives a chance in percent, OpenWeatherMap a depth in mm.
	readonly property string rainUnits: WeatherApi.getRainUnits(Plasmoid.configuration)
	readonly property real maxRain: rainUnits === '%' ? 100 : 2 // what fills the bar
	readonly property string units: Plasmoid.configuration.weatherUnits

	visible: WeatherApi.weatherIsSetup(Plasmoid.configuration) && hours.length > 0
	radius: Kirigami.Units.cornerRadius * 2
	color: Qt.alpha(Kirigami.Theme.textColor, 0.05)
	implicitHeight: content.implicitHeight + Kirigami.Units.largeSpacing * 2

	// The temperature curve. Every column has a slot of bandHeight for its temperature; the
	// curve and the dots are placed by pointY() so that they agree.
	readonly property color lineColor: Kirigami.Theme.neutralTextColor
	readonly property real labelSpace: Math.ceil(Kirigami.Theme.defaultFont.pixelSize * 1.5)
	readonly property real curveTop: labelSpace + Kirigami.Units.smallSpacing
	readonly property real curveHeight: Kirigami.Units.gridUnit * 1.8
	readonly property real bandHeight: curveTop + curveHeight + Kirigami.Units.smallSpacing * 1.5
	// A missing temperature takes the one before it, so one gap doesn't break the curve.
	readonly property var temps: {
		var out = []
		var last = null
		for (var i = 0; i < hours.length; i++) {
			var t = hours[i].temp
			if (typeof t === 'number' && !isNaN(t)) {
				last = t
			}
			out.push(last)
		}
		var first = out.find(function (t) { return t !== null })
		return first === undefined ? [] : out.map(function (t) { return t === null ? first : t })
	}
	// Flat weather shouldn't turn a degree of change into a mountain, so the curve covers at
	// least six degrees.
	readonly property real tempMin: temps.length ? Math.min.apply(null, temps) : 0
	readonly property real tempMax: temps.length ? Math.max.apply(null, temps) : 0
	readonly property real tempSpan: Math.max(tempMax - tempMin, 6)
	readonly property real tempBase: (tempMax + tempMin) / 2 - tempSpan / 2

	property Item firstColumn: null
	readonly property real bandTop: firstColumn
		? content.y + columns.y + firstColumn.y + firstColumn.slotItem.y : 0

	function pointY(i) {
		return curveTop + (1 - (temps[i] - tempBase) / tempSpan) * curveHeight
	}

	// A smooth curve through the points that doesn't overshoot between them (monotone cubic),
	// as SVG path data. `close` adds the way round the bottom of the band, for the fill.
	function curvePath(close) {
		var n = temps.length
		if (n < 2 || columns.width <= 0) {
			return ''
		}
		var dx = columns.width / n
		var xs = [], ys = [], d = [], m = []
		for (var i = 0; i < n; i++) {
			xs.push((i + 0.5) * dx)
			ys.push(pointY(i))
		}
		for (i = 0; i < n - 1; i++) {
			d.push((ys[i + 1] - ys[i]) / dx)
		}
		m.push(d[0])
		for (i = 1; i < n - 1; i++) {
			m.push(d[i - 1] * d[i] <= 0 ? 0 : (d[i - 1] + d[i]) / 2)
		}
		m.push(d[n - 2])
		for (i = 0; i < n - 1; i++) {
			if (d[i] === 0) {
				m[i] = 0
				m[i + 1] = 0
				continue
			}
			var a = m[i] / d[i], b = m[i + 1] / d[i], s = a * a + b * b
			if (s > 9) {
				var t = 3 / Math.sqrt(s)
				m[i] = t * a * d[i]
				m[i + 1] = t * b * d[i]
			}
		}
		var path = 'M ' + xs[0] + ' ' + ys[0]
		for (i = 0; i < n - 1; i++) {
			path += ' C ' + (xs[i] + dx / 3) + ' ' + (ys[i] + m[i] * dx / 3)
				+ ' ' + (xs[i + 1] - dx / 3) + ' ' + (ys[i + 1] - m[i + 1] * dx / 3)
				+ ' ' + xs[i + 1] + ' ' + ys[i + 1]
		}
		if (close) {
			path += ' L ' + xs[n - 1] + ' ' + bandHeight + ' L ' + xs[0] + ' ' + bandHeight + ' Z'
		}
		return path
	}

	function hourLabel(index) {
		if (index === 0) {
			return i18nc("the current hour in the forecast", "Now")
		}
		var d = new Date(hours[index].dt * 1000)
		if (appletConfig.clock24h) {
			return Qt.formatTime(d, "HH")
		}
		// 12-hour clock: bare numbers, with AM/PM where it changes from the previous column.
		var prev = new Date(hours[index - 1].dt * 1000)
		var h = d.getHours() % 12 === 0 ? 12 : d.getHours() % 12
		if ((prev.getHours() < 12) !== (d.getHours() < 12)) {
			return h + " " + (d.getHours() < 12 ? Qt.locale().amText : Qt.locale().pmText)
		}
		return "" + h
	}

	Shape {
		x: content.x + columns.x
		y: strip.bandTop
		width: columns.width
		height: strip.bandHeight
		visible: strip.temps.length > 1
		// Smooth edges without relying on a newer Qt's curve renderer.
		layer.enabled: true
		layer.samples: 4

		ShapePath {
			strokeColor: "transparent"
			fillGradient: LinearGradient {
				y1: strip.curveTop
				y2: strip.bandHeight
				GradientStop { position: 0; color: Qt.alpha(strip.lineColor, 0.28) }
				GradientStop { position: 1; color: Qt.alpha(strip.lineColor, 0) }
			}
			PathSvg { path: strip.curvePath(true) }
		}
		ShapePath {
			strokeColor: strip.lineColor
			strokeWidth: 2
			fillColor: "transparent"
			capStyle: ShapePath.RoundCap
			PathSvg { path: strip.curvePath(false) }
		}
	}

	ColumnLayout {
		id: content
		anchors.left: parent.left
		anchors.right: parent.right
		anchors.verticalCenter: parent.verticalCenter
		anchors.leftMargin: Kirigami.Units.smallSpacing
		anchors.rightMargin: Kirigami.Units.smallSpacing
		spacing: 0

		RowLayout {
			id: columns
			Layout.fillWidth: true
			spacing: 0

			Repeater {
				model: strip.hours
				onItemAdded: (index, item) => {
					if (index === 0) {
						strip.firstColumn = item
					}
				}

				ColumnLayout {
					Layout.fillWidth: true
					Layout.preferredWidth: 1
					spacing: Math.round(Kirigami.Units.smallSpacing / 2)

					readonly property real rain: modelData.precipitation || 0
					readonly property Item slotItem: tempSlot

					HoverHandler {
						id: hover
					}
					PlasmaComponents3.ToolTip {
						visible: hover.hovered && text !== ''
						delay: Kirigami.Units.toolTipDelay
						text: {
							var lines = []
							if (modelData.description) {
								lines.push(modelData.description.charAt(0).toUpperCase() + modelData.description.slice(1))
							}
							var wind = WeatherFormat.windText(modelData, strip.units)
							if (wind) {
								lines.push(i18nc("label before the wind speed and direction", "Wind: %1", wind))
							}
							if (rain > 0) {
								lines.push(i18nc("label before the rain amount", "Rain: %1", WeatherFormat.rainText(rain, strip.units, strip.rainUnits)))
							}
							return lines.join('\n')
						}
					}

					PlasmaComponents3.Label {
						Layout.alignment: Qt.AlignHCenter
						text: strip.hourLabel(index)
						font.pixelSize: Math.round(Kirigami.Theme.smallFont.pixelSize * 0.95)
						opacity: 0.65
					}
					FontIcon {
						Layout.alignment: Qt.AlignHCenter
						source: modelData.iconName || ''
						color: Kirigami.Theme.textColor
						showOutline: Plasmoid.configuration.showOutlines
						height: Kirigami.Units.iconSizes.smallMedium
						Layout.preferredHeight: height
						Layout.preferredWidth: height * 1.3
					}
					// The temperature, above its dot on the curve.
					Item {
						id: tempSlot
						Layout.fillWidth: true
						implicitHeight: strip.bandHeight

						Rectangle {
							visible: strip.temps.length > index
							width: Kirigami.Units.smallSpacing * 1.5
							height: width
							radius: width / 2
							color: strip.lineColor
							x: (parent.width - width) / 2
							y: strip.temps.length > index ? strip.pointY(index) - height / 2 : 0
						}
						PlasmaComponents3.Label {
							anchors.horizontalCenter: parent.horizontalCenter
							y: strip.temps.length > index ? strip.pointY(index) - height - Kirigami.Units.smallSpacing * 1.5 : 0
							text: typeof modelData.temp === 'number' ? Math.round(modelData.temp) + '°' : ''
							font.weight: Font.DemiBold
						}
					}
					// Rain bar, bottom-aligned in a fixed-height slot.
					Item {
						Layout.alignment: Qt.AlignHCenter
						implicitWidth: Math.round(Kirigami.Units.gridUnit * 1.0)
						implicitHeight: Math.round(Kirigami.Units.gridUnit * 0.8)
						Rectangle {
							anchors.bottom: parent.bottom
							width: parent.width
							height: rain > 0 ? Math.max(2, Math.round(parent.height * Math.min(rain / strip.maxRain, 1))) : 0
							radius: 2
							color: Qt.alpha(Kirigami.Theme.highlightColor, 0.75)
						}
					}
					PlasmaComponents3.Label {
						Layout.alignment: Qt.AlignHCenter
						text: rain > 0 ? WeatherFormat.rainText(rain, strip.units, strip.rainUnits) : " "
						font.pixelSize: Math.round(Kirigami.Theme.smallFont.pixelSize * 0.85)
						opacity: 0.6
					}
				}
			}
		}

		Rectangle {
			visible: daily.visible
			Layout.fillWidth: true
			Layout.topMargin: Kirigami.Units.smallSpacing
			Layout.bottomMargin: Kirigami.Units.smallSpacing
			implicitHeight: 1
			color: Qt.alpha(Kirigami.Theme.textColor, 0.1)
		}
		DailyLine {
			id: daily
			Layout.fillWidth: true
		}
	}
}
