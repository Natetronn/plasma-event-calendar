.pragma library

function openGoogleCalendarNewEventUrl(date) {
	function dateString(year, month, day) {
		var s = '' + year
		s += (month < 10 ? '0' : '') + month
		s += (day < 10 ? '0' : '') + day
		return s
	}

	var nextDay = new Date(date.getFullYear(), date.getMonth(), date.getDate() + 1)

	var url = 'https://calendar.google.com/calendar/render?action=TEMPLATE'
	var startDate = dateString(date.getFullYear(), date.getMonth() + 1, date.getDate())
	var endDate = dateString(nextDay.getFullYear(), nextDay.getMonth() + 1, nextDay.getDate())
	url += '&dates=' + startDate + '/' + endDate
	Qt.openUrlExternally(url)
}

function isSameDate(a, b) {
	// console.log('isSameDate', a, b)
	return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate()
}
function isDateEarlier(a, b) {
	var c = new Date(b.getFullYear(), b.getMonth(), b.getDate()) // midnight of date b
	return a < c
}
function isDateAfter(a, b) {
	var c = new Date(b.getFullYear(), b.getMonth(), b.getDate() + 1) // midnight of next day after b
	return a >= c
}
function dateTimeString(d) {
	return d.toISOString()
}
function dateString(d) {
	return d.toISOString().substr(0, 10)
}
function localeDateString(d) {
	return Qt.formatDateTime(d, 'yyyy-MM-dd')
}
function isValidDate(d) {
	if (d === null) {
		return false
	} else if (isNaN(d)) {
		return false
	} else {
		return true
	}
}

function renderText(text) {
	// console.log('renderText')
	if (typeof text === 'undefined') {
		return ''
	}
	var out = text
	// text && console.log('renderText', text)
	
	// Render links
	// Google doesn't auto-convert links to anchor tags when you paste a link in the description.
	// However, we should treat it as a link. This simple regex replacement works when we're not
	// dealing with HTML. So if we see an HTML anchor tag, skip it and assume the link has been
	// formatted.
	if (out.indexOf('<a href') === -1) {
		var rUrl = /(http|https):\/\/[\w-]+(\.[\w-]+)+([\w.,@?^=%&amp;:\/~+#-]*[\w@?^=%&amp;\/~+#-])?/gi
		out = out.replace(rUrl, function(m) {
			// Google replaces ampersands with HTML the entity in the url text.
			var encodedUrl = m.replace(/\&/g, '&amp;')

			// console.log('        m', m)
			// console.log('      enc', encodedUrl)

			// Add extra space at the end to prevent styling entire text as a link when ending with a link.
			return '<a href="' + m + '">' + encodedUrl + '</a>' + '&nbsp;'
		})
	}
	// text && console.log('    Links', out)

	// Render new lines
	// out = out.replace(/\n/g, '<br>')
	// text && console.log('    Newlines', out)

	// Remove leading new line, as Google sometimes adds them.
	out = out.replace(/^(\<br\>)+/, '')
	// text && console.log('    LeadingBR', out)

	return out
}

// Merge values of objB into objA
function merge(objA, objB) {
	var keys = Object.keys(objB)
	for (var i = 0; i < keys.length; i++) {
		var key = keys[i]
		objA[key] = objB[key]
	}
}

// Remove keys from objA that are missing in objB
function removeMissingKeys(objA, objB) {
	var keys = Object.keys(objA)
	for (var i = 0; i < keys.length; i++) {
		var key = keys[i]
		if (typeof objB[key] === 'undefined') {
			delete objA[key]
		}
	}
}

// The next timed event (not all-day) that hasn't ended, within `days` days of now, or null.
// Used for the "Up next" card and the agenda's "in 25 min" pill.
function findNextEvent(items, now, days) {
	var limit = new Date(now)
	limit.setDate(limit.getDate() + (days || 7))
	var best = null
	for (var i = 0; i < (items || []).length; i++) {
		var e = items[i]
		if (!e.startDateTime || !e.endDateTime || (e.start && e.start.date)) {
			continue
		}
		if (e.endDateTime <= now || e.startDateTime > limit) {
			continue
		}
		if (!best || e.startDateTime < best.startDateTime) {
			best = e
		}
	}
	return best
}

// For putting calendar text (event titles come from other people's invitations too) into
// rich-text labels and tooltips.
function escapeHtml(text) {
	return ('' + text).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;')
}


// Base64 of a string's UTF-8 bytes. Qt.atob()/Qt.btoa() on strings are deprecated in Qt 6 (their
// output differs from the web API), and the settings store calendar lists as base64 JSON, so
// this keeps that format: standard base64, UTF-8 inside.
var base64Alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'

function base64Encode(text) {
	var bytes = []
	for (var i = 0; i < text.length; i++) {
		var c = text.charCodeAt(i)
		if (c >= 0xD800 && c < 0xDC00 && i + 1 < text.length) { // surrogate pair
			c = 0x10000 + ((c - 0xD800) << 10) + (text.charCodeAt(++i) - 0xDC00)
		}
		if (c < 0x80) {
			bytes.push(c)
		} else if (c < 0x800) {
			bytes.push(0xC0 | (c >> 6), 0x80 | (c & 63))
		} else if (c < 0x10000) {
			bytes.push(0xE0 | (c >> 12), 0x80 | ((c >> 6) & 63), 0x80 | (c & 63))
		} else {
			bytes.push(0xF0 | (c >> 18), 0x80 | ((c >> 12) & 63), 0x80 | ((c >> 6) & 63), 0x80 | (c & 63))
		}
	}
	var out = ''
	for (var j = 0; j < bytes.length; j += 3) {
		var n = (bytes[j] << 16) | ((bytes[j + 1] || 0) << 8) | (bytes[j + 2] || 0)
		out += base64Alphabet[(n >> 18) & 63] + base64Alphabet[(n >> 12) & 63]
		out += j + 1 < bytes.length ? base64Alphabet[(n >> 6) & 63] : '='
		out += j + 2 < bytes.length ? base64Alphabet[n & 63] : '='
	}
	return out
}

function base64Decode(data) {
	var bytes = []
	var bits = 0
	var acc = 0
	for (var i = 0; i < data.length; i++) {
		var v = base64Alphabet.indexOf(data[i])
		if (v < 0) {
			continue // '=' padding, whitespace
		}
		acc = (acc << 6) | v
		bits += 6
		if (bits >= 8) {
			bits -= 8
			bytes.push((acc >> bits) & 255)
		}
	}
	var text = ''
	for (var k = 0; k < bytes.length; k++) {
		var b = bytes[k]
		var cp
		if (b < 0x80) {
			cp = b
		} else if (b >= 0xF0) {
			cp = ((b & 7) << 18) | ((bytes[++k] & 63) << 12) | ((bytes[++k] & 63) << 6) | (bytes[++k] & 63)
		} else if (b >= 0xE0) {
			cp = ((b & 15) << 12) | ((bytes[++k] & 63) << 6) | (bytes[++k] & 63)
		} else {
			cp = ((b & 31) << 6) | (bytes[++k] & 63)
		}
		text += String.fromCodePoint(cp)
	}
	return text
}

// The names given to Google calendars and task lists in the widget's settings (the googleLabels
// setting): {id: name}. Empty if unset or unreadable.
function parseGoogleLabels(value) {
	if (!value) {
		return {}
	}
	try {
		var labels = JSON.parse(base64Decode(value))
		return labels && typeof labels === 'object' && !Array.isArray(labels) ? labels : {}
	} catch (e) {
		return {}
	}
}
