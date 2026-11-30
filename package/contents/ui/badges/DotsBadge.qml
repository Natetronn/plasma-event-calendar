import QtQuick
import org.kde.kirigami as Kirigami

Item {
	id: dotsBadge
	property int dotSize: Math.max(4, Math.round(Kirigami.Units.smallSpacing * 1.25)) + dotBorderWidth*2
	property color dotColor: Kirigami.Theme.highlightColor
	property int dotBorderWidth: plasmoid.configuration.showOutlines ? 1 : 0
	property color dotBorderColor: Kirigami.Theme.backgroundColor

	Row {
		anchors.horizontalCenter: dotsBadge.horizontalCenter
		anchors.bottom: dotsBadge.bottom
		anchors.bottomMargin: Math.round(dotsBadge.height * 0.16)
		spacing: Math.round(Kirigami.Units.smallSpacing * 0.75)

		Rectangle {
			visible: (dayStyle.eventColors.length || modelEventsCount) >= 1 // one dot per calendar colour
			width: dotsBadge.dotSize
			height: dotsBadge.dotSize
			radius: width / 2
			color: dayStyle.eventColors.length > 0 ? dayStyle.eventColors[0] : (dayStyle.eventColors.length > 0 ? dayStyle.eventColors[0] : dotsBadge.dotColor)
			border.width: dotsBadge.dotBorderWidth
			border.color: dotsBadge.dotBorderColor
		}
		Rectangle {
			visible: (dayStyle.eventColors.length || modelEventsCount) >= 2 // one dot per calendar colour
			width: dotsBadge.dotSize
			height: dotsBadge.dotSize
			radius: width / 2
			color: dayStyle.eventColors.length > 1 ? dayStyle.eventColors[1] : (dayStyle.eventColors.length > 0 ? dayStyle.eventColors[0] : dotsBadge.dotColor)
			border.width: dotsBadge.dotBorderWidth
			border.color: dotsBadge.dotBorderColor
		}
		Rectangle {
			visible: (dayStyle.eventColors.length || modelEventsCount) >= 3 // one dot per calendar colour
			width: dotsBadge.dotSize
			height: dotsBadge.dotSize
			radius: width / 2
			color: dayStyle.eventColors.length > 2 ? dayStyle.eventColors[2] : (dayStyle.eventColors.length > 0 ? dayStyle.eventColors[0] : dotsBadge.dotColor)
			border.width: dotsBadge.dotBorderWidth
			border.color: dotsBadge.dotBorderColor
		}
	}
}

