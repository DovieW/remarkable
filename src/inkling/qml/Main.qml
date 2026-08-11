import QtQuick 2.15
import net.asivery.AppLoad 1.0
import net.asivery.ApploadUtils
import xofm.libs.ghostbuster 1.0

Rectangle {
    id: root
    color: paper
    focus: true
    signal close
    function unloading() { exitApp() }

    readonly property color ink: "#171713"
    readonly property color paper: "#ffffff"
    readonly property color muted: "#6a685f"
    readonly property color line: "#d7d4ca"
    readonly property color accent: "#c84c2d"
    readonly property real unit: Math.max(0.72, Math.min(width / 1404, height / 1404))

    property var strokes: []
    property var currentStroke: null
    property string activeTool: "pen"
    property bool replyOnRight: false
    property string latestReply: ""
    property string statusText: ""
    property bool statusError: false
    property bool busy: false
    property bool dirty: false
    property int revision: 0
    property int lastSubmittedRevision: 0
    property int partialChanges: 0
    property bool restored: false
    property bool shuttingDown: false

    function copyArray(value) { return value ? value.slice(0) : [] }
    function hasMarks() { return strokes.length > 0 || (currentStroke && currentStroke.points.length > 0) }
    function persistState() {
        if (!restored) return
        endpoint.sendMessage(1, JSON.stringify({
            version: 1,
            strokes: strokes,
            tool: activeTool,
            reply_on_right: replyOnRight,
            dirty: dirty,
            revision: revision,
            last_submitted_revision: lastSubmittedRevision,
            surface_width: drawingSurface.width,
            surface_height: drawingSurface.height
        }))
    }
    function fullRefresh(reason) {
        partialChanges = 0
        ghostBuster.forceClearNow(reason)
    }
    function visualChanged() {
        partialChanges += 1
        if (partialChanges >= 7) fullRefresh("inkling drawing cadence")
    }
    function redraw() { inkCanvas.requestPaint(); fullRefresh("inkling canvas") }
    function armIdle() {
        idleTimer.stop()
        if (!shuttingDown && dirty && hasMarks() && !busy) idleTimer.start()
    }
    function noteChanged() {
        revision += 1
        dirty = true
        visualChanged()
        persistState()
    }
    function submitIfIdle() {
        if (shuttingDown || busy || !dirty || !hasMarks() || revision === lastSubmittedRevision) return
        var submittedRevision = revision
        busy = true
        statusError = false
        statusText = "thinking"
        lastSubmittedRevision = submittedRevision
        dirty = false
        persistState()
        endpoint.sendMessage(2, String(submittedRevision))
        fullRefresh("inkling submission")
    }
    function clearPage() {
        strokes = []
        currentStroke = null
        dirty = false
        revision += 1
        lastSubmittedRevision = revision
        idleTimer.stop()
        persistState()
        redraw()
    }
    function applyState(contents) {
        try {
            var state = JSON.parse(contents)
            var canvas = state.canvas || {}
            strokes = canvas.strokes || []
            activeTool = canvas.tool === "eraser" ? "eraser" : "pen"
            replyOnRight = !!canvas.reply_on_right
            dirty = !!canvas.dirty
            revision = Number(canvas.revision) || 0
            lastSubmittedRevision = Number(canvas.last_submitted_revision) || 0
            latestReply = state.reply || ""
            restored = true
            redraw()
            armIdle()
        } catch (error) {
            restored = true
            statusError = true
            statusText = "state could not be restored"
        }
    }
    function finishRequest(reply) {
        latestReply = reply
        busy = false
        statusError = false
        statusText = ""
        fullRefresh("inkling response")
        persistState()
        armIdle()
    }
    function exitApp() {
        if (shuttingDown) return
        shuttingDown = true
        idleTimer.stop()
        persistState()
        endpoint.terminate()
    }

    AppLoad {
        id: endpoint
        applicationID: "inkling"
        onMessageReceived: (type, contents) => {
            if (type === 101) root.applyState(contents)
            else if (type === 102) root.finishRequest(contents)
            else if (type === 103) { root.statusText = contents; root.statusError = false }
            else if (type === 104) {
                root.busy = false
                root.statusText = contents
                root.statusError = true
                root.persistState()
            }
            else if (type === 105) root.clearPage()
            else if (type === 106) root.addModelVector(contents)
        }
    }

    Timer { id: idleTimer; interval: 5000; repeat: false; onTriggered: root.submitIfIdle() }

    function addModelVector(contents) {
        try {
            var drawing = JSON.parse(contents)
            var quadrants = {
                top_left: { x: 0.04, y: 0.04 },
                top_right: { x: 0.54, y: 0.04 },
                bottom_left: { x: 0.04, y: 0.54 },
                bottom_right: { x: 0.54, y: 0.54 }
            }
            var origin = quadrants[drawing.quadrant]
            if (!origin || !drawing.paths || drawing.paths.length < 1) return
            var rows = strokes.slice(0)
            for (var pathIndex = 0; pathIndex < drawing.paths.length && pathIndex < 8 && rows.length < 256; pathIndex++) {
                var source = drawing.paths[pathIndex]
                if (!source || source.length < 1) continue
                var points = []
                for (var pointIndex = 0; pointIndex < source.length && pointIndex < 64; pointIndex++) {
                    var point = source[pointIndex]
                    var localX = Math.max(0, Math.min(1, Number(point.x)))
                    var localY = Math.max(0, Math.min(1, Number(point.y)))
                    points.push({ x: origin.x + localX * 0.42, y: origin.y + localY * 0.42 })
                }
                if (points.length > 0) rows.push({ tool: "pen", points: points })
            }
            strokes = rows
            currentStroke = null
            revision += 1
            dirty = false
            lastSubmittedRevision = revision
            persistState()
            inkCanvas.requestPaint()
            fullRefresh("inkling model drawing")
        } catch (error) {
            statusError = true
            statusText = "drawing could not be placed"
        }
    }

    DisplayMethodArea { anchors.fill: parent; displayMethod: DisplayMethodArea.Content }

    Rectangle {
        id: toolbar
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 68 * unit
        color: paper
        border.color: line
        border.width: 1

        Text {
            anchors.left: parent.left; anchors.leftMargin: 22 * unit
            anchors.verticalCenter: parent.verticalCenter
            text: "INKLING"; color: ink
            font.family: "Noto Serif"; font.pixelSize: 25 * unit; font.weight: Font.DemiBold
        }

        Row {
            anchors.centerIn: parent; spacing: 10 * unit
            Repeater {
                model: ["PEN", "ERASER", "CLEAR", "SIDEBAR"]
                Rectangle {
                    required property string modelData
                    width: modelData === "SIDEBAR" ? 118 * unit : 104 * unit
                    height: 44 * unit
                    color: ((modelData === "PEN" && activeTool === "pen") || (modelData === "ERASER" && activeTool === "eraser") || toolTap.pressed) ? ink : paper
                    border.color: ink; border.width: 2 * unit
                    Text { anchors.centerIn: parent; text: modelData; color: parent.color === ink ? paper : ink; font.family: "Noto Mono"; font.pixelSize: 13 * unit; font.bold: true }
                    MouseArea {
                        id: toolTap; anchors.fill: parent
                        onClicked: {
                            if (modelData === "PEN") activeTool = "pen"
                            else if (modelData === "ERASER") activeTool = "eraser"
                            else if (modelData === "CLEAR") root.clearPage()
                            else { replyOnRight = !replyOnRight; Qt.callLater(root.redraw) }
                            persistState()
                        }
                    }
                }
            }
        }

        Text {
            anchors.right: exitButton.left; anchors.rightMargin: 18 * unit
            anchors.verticalCenter: parent.verticalCenter
            text: busy ? "THINKING" : statusText.toUpperCase()
            color: statusError ? accent : muted
            font.family: "Noto Mono"; font.pixelSize: 12 * unit; font.bold: true
        }
        Rectangle {
            id: exitButton
            anchors.right: parent.right; anchors.rightMargin: 16 * unit; anchors.verticalCenter: parent.verticalCenter
            width: 82 * unit; height: 44 * unit
            color: exitTap.pressed ? paper : ink; border.color: ink; border.width: 2 * unit
            Text { anchors.centerIn: parent; text: "EXIT"; color: parent.color === ink ? paper : ink; font.family: "Noto Mono"; font.pixelSize: 13 * unit; font.bold: true }
            MouseArea { id: exitTap; anchors.fill: parent; onClicked: root.exitApp() }
        }
    }

    Item {
        id: drawingSurface
        anchors.left: parent.left
        anchors.top: toolbar.bottom
        anchors.right: replyOnRight ? replyPanel.left : parent.right
        anchors.bottom: replyOnRight ? parent.bottom : replyPanel.top

        Rectangle { anchors.fill: parent; color: paper }
        Canvas {
            id: inkCanvas
            anchors.fill: parent
            antialiasing: true
            onPaint: {
                var context = getContext("2d")
                context.clearRect(0, 0, width, height)
                context.fillStyle = root.paper
                context.fillRect(0, 0, width, height)
                var rows = root.strokes.slice(0)
                if (root.currentStroke) rows.push(root.currentStroke)
                for (var s = 0; s < rows.length; s++) {
                    var stroke = rows[s]
                    if (!stroke.points || stroke.points.length < 1) continue
                    context.strokeStyle = stroke.tool === "eraser" ? root.paper : root.ink
                    context.lineWidth = (stroke.tool === "eraser" ? 18 : 3.2) * root.unit
                    context.lineCap = "round"
                    context.lineJoin = "round"
                    context.beginPath()
                    context.moveTo(stroke.points[0].x * width, stroke.points[0].y * height)
                    for (var p = 1; p < stroke.points.length; p++) context.lineTo(stroke.points[p].x * width, stroke.points[p].y * height)
                    if (stroke.points.length === 1) context.lineTo(stroke.points[0].x * width + 0.1, stroke.points[0].y * height + 0.1)
                    context.stroke()
                }
            }
        }
        MouseArea {
            id: penInput
            anchors.fill: parent
            preventStealing: true
            onPressed: function(mouse) {
                idleTimer.stop()
                currentStroke = { tool: activeTool, points: [{ x: mouse.x / width, y: mouse.y / height }] }
                inkCanvas.requestPaint()
            }
            onPositionChanged: function(mouse) {
                if (!pressed || !currentStroke) return
                var points = currentStroke.points.slice(0)
                var next = { x: Math.max(0, Math.min(1, mouse.x / width)), y: Math.max(0, Math.min(1, mouse.y / height)) }
                var last = points[points.length - 1]
                var dx = (next.x - last.x) * width, dy = (next.y - last.y) * height
                if (dx * dx + dy * dy < 2.25) return
                if (points.length < 1000) points.push(next)
                currentStroke = { tool: currentStroke.tool, points: points }
                inkCanvas.requestPaint()
            }
            onReleased: function(mouse) {
                if (!currentStroke) return
                var rows = strokes.slice(0)
                if (rows.length >= 256) {
                    currentStroke = null
                    statusError = true
                    statusText = "page is full; clear it to continue"
                    inkCanvas.requestPaint()
                    return
                }
                rows.push(currentStroke)
                strokes = rows
                currentStroke = null
                root.noteChanged()
                inkCanvas.requestPaint()
                root.armIdle()
            }
            onCanceled: { currentStroke = null; inkCanvas.requestPaint() }
        }
    }

    Rectangle {
        id: replyPanel
        width: replyOnRight ? Math.max(300 * unit, parent.width * 0.27) : parent.width
        height: replyOnRight ? parent.height - toolbar.height : Math.max(190 * unit, parent.height * 0.22)
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        color: "#f5f4ef"
        border.color: line
        border.width: 2 * unit

        Flickable {
            anchors.fill: parent
            anchors.margins: 24 * unit
            contentWidth: width
            contentHeight: Math.max(height, responseText.paintedHeight)
            clip: true
            Text {
                id: responseText
                width: parent.width
                text: latestReply
                color: ink
                wrapMode: Text.WordWrap
                font.family: "Noto Serif"
                font.pixelSize: (replyOnRight ? 24 : 27) * unit
                lineHeight: 1.15
            }
        }
    }
}
