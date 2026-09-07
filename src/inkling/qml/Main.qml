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
    property var nativeInkSurface: null
    readonly property bool nativeInkEnabled: nativeInkSurface !== null
    property var pendingSegments: []
    property bool fullRedrawPending: true
    property string activeTool: "pen"
    property bool replyOnRight: false
    property string latestReply: ""
    property string statusText: ""
    property bool statusError: false
    property bool busy: false
    property bool conversationBusy: false
    property bool statusModalVisible: false
    property bool promptModalVisible: false
    property bool statsLoading: false
    property string statsModel: "openai/gpt-5.6-luna"
    property string selectedModel: "gpt-5.6-luna"
    property int statsContextTokens: 0
    property int statsContextLimit: 128000
    property string statsServiceTier: "fast/priority"
    property string selectedServiceTier: "fast"
    property string statsLastServiceTier: "not yet observed"
    property int statsCompactions: 0
    property int statsTurns: 0
    property string promptContents: ""
    property bool dirty: false
    property int revision: 0
    property int lastSubmittedRevision: 0
    property int idleDelaySeconds: 5
    property bool autoSendPaused: false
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
            send_delay_seconds: idleDelaySeconds,
            auto_send_paused: autoSendPaused,
            surface_width: drawingSurface.width,
            surface_height: drawingSurface.height
        }))
    }
    function schedulePersist() {
        persistTimer.restart()
    }
    function fullRefresh(reason) {
        partialChanges = 0
        ghostBuster.forceClearNow(reason)
    }
    function visualChanged() {
        partialChanges += 1
        if (partialChanges >= 30) cleanupRefresh.restart()
    }
    function redraw() {
        pendingSegments = []
        fullRedrawPending = true
        if (!nativeInkEnabled) inkCanvas.requestPaint()
        fullRefresh("inkling canvas")
    }
    function queueInkSegment(tool, first, second) {
        pendingSegments.push({ tool: tool, first: first, second: second })
        inkCanvas.requestPaint()
    }
    function beginStroke(x, y) {
        idleTimer.stop()
        var point = { x: x / drawingSurface.width, y: y / drawingSurface.height }
        currentStroke = { tool: activeTool, points: [point] }
        queueInkSegment(activeTool, point, point)
    }
    function extendStroke(x, y) {
        if (!currentStroke) return
        var points = currentStroke.points
        var next = {
            x: Math.max(0, Math.min(1, x / drawingSurface.width)),
            y: Math.max(0, Math.min(1, y / drawingSurface.height))
        }
        var last = points[points.length - 1]
        var dx = (next.x - last.x) * drawingSurface.width
        var dy = (next.y - last.y) * drawingSurface.height
        if (dx * dx + dy * dy < 2.25 || points.length >= 1000) return
        points.push(next)
        queueInkSegment(currentStroke.tool, last, next)
    }
    function finishStroke() {
        if (!currentStroke) return
        var rows = strokes.slice(0)
        if (rows.length >= 256) {
            currentStroke = null
            statusError = true
            statusText = "page is full; clear it to continue"
            redraw()
            return
        }
        rows.push(currentStroke)
        strokes = rows
        currentStroke = null
        noteChanged()
        armIdle()
    }
    function acceptNativeStroke(stroke) {
        var rows = strokes.slice(0)
        if (rows.length >= 256) {
            statusError = true
            statusText = "page is full; clear it to continue"
            return
        }
        rows.push(stroke)
        strokes = rows
        noteChanged()
        armIdle()
    }
    function createNativeInkSurface() {
        try {
            var component = 'import QtQuick 2.15\n' +
                            'import net.asivery.Inkling 1.0\n' +
                            'InkSurface { anchors.fill: parent; z: 2 }'
            nativeInkSurface = Qt.createQmlObject(component, drawingSurface, "inklingNativeInk")
            nativeInkSurface.strokes = strokes
            nativeInkSurface.tool = activeTool
        } catch (error) {
            nativeInkSurface = null
        }
    }
    function armIdle() {
        idleTimer.stop()
        if (!autoSendPaused && !shuttingDown && !statusModalVisible && !promptModalVisible && dirty && hasMarks() && !busy) idleTimer.start()
    }
    function noteChanged() {
        revision += 1
        dirty = true
        visualChanged()
        schedulePersist()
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
    function undoStroke() {
        if(currentStroke || (nativeInkSurface && nativeInkSurface.drawing) || !strokes.length)return
        strokes=strokes.slice(0,-1);noteChanged();redraw();armIdle()
    }
    function toggleAutoSend() {
        autoSendPaused=!autoSendPaused;persistState();armIdle()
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
            autoSendPaused = !!canvas.auto_send_paused
            dirty = !!canvas.dirty
            revision = Number(canvas.revision) || 0
            lastSubmittedRevision = Number(canvas.last_submitted_revision) || 0
            var savedDelay = Math.round(Number(canvas.send_delay_seconds))
            idleDelaySeconds = savedDelay >= 1 && savedDelay <= 5 ? savedDelay : 5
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
    function applyStats(contents) {
        try {
            var stats = JSON.parse(contents)
            statsModel = stats.model || statsModel
            selectedModel = statsModel.replace("openai/", "")
            statsContextTokens = Number(stats.context_tokens) || 0
            statsContextLimit = Number(stats.context_limit) || 128000
            statsServiceTier = stats.service_tier || "fast/priority"
            selectedServiceTier = statsServiceTier === "normal" ? "normal" : "fast"
            statsLastServiceTier = stats.last_service_tier || "not yet observed"
            statsCompactions = Number(stats.compactions) || 0
            statsTurns = Number(stats.turns) || 0
            statsLoading = false
            conversationBusy = false
            fullRefresh("inkling status")
        } catch (error) {
            statsLoading = false
            conversationBusy = false
            statusError = true
            statusText = "status could not be read"
        }
    }
    function openStatus() {
        idleTimer.stop()
        statusModalVisible = true
        statsLoading = true
        conversationBusy = true
        endpoint.sendMessage(3, "status")
        fullRefresh("inkling status opened")
    }
    function updateSettings(model, tier) {
        selectedModel = model
        selectedServiceTier = tier
        conversationBusy = true
        statusText = "saving settings"
        endpoint.sendMessage(7, JSON.stringify({ model: model, service_tier: tier }))
    }
    function clearConversationFinished(message) {
        latestReply = ""
        busy = false
        conversationBusy = false
        statsLoading = false
        statusError = false
        statusText = message
        dirty = false
        lastSubmittedRevision = revision
        persistState()
        fullRefresh("inkling conversation cleared")
    }
    function exitApp() {
        if (shuttingDown) return
        shuttingDown = true
        idleTimer.stop()
        persistTimer.stop()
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
                root.conversationBusy = false
                root.statsLoading = false
                root.statusText = contents
                root.statusError = true
                root.persistState()
            }
            else if (type === 105) root.clearPage()
            else if (type === 106) root.addModelVector(contents)
            else if (type === 107) root.applyStats(contents)
            else if (type === 108) {
                root.conversationBusy = false
                root.statusText = contents
                root.statusError = false
                root.fullRefresh("inkling compacted")
            }
            else if (type === 109) root.clearConversationFinished(contents)
            else if (type === 110) {
                root.promptContents = contents
                root.promptModalVisible = true
                root.conversationBusy = false
                root.fullRefresh("inkling prompt opened")
            }
        }
    }

    Timer { id: cleanupRefresh; interval: 1500; repeat: false; onTriggered: {
        if(currentStroke || (nativeInkSurface && nativeInkSurface.drawing)){restart();return}
        root.fullRefresh("inkling drawing cadence")
    } }
    Timer { id: idleTimer; interval: root.idleDelaySeconds * 1000; repeat: false; onTriggered: root.submitIfIdle() }
    Timer { id: persistTimer; interval: 80; repeat: false; onTriggered: root.persistState() }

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
            redraw()
        } catch (error) {
            statusError = true
            statusText = "drawing could not be placed"
        }
    }

    onStrokesChanged: {
        if (nativeInkSurface) nativeInkSurface.strokes = strokes
    }
    onActiveToolChanged: {
        if (nativeInkSurface) nativeInkSurface.tool = activeTool
    }
    Component.onCompleted: createNativeInkSurface()

    DisplayMethodArea {
        anchors.fill: parent
        displayMethod: (currentStroke || (nativeInkSurface && nativeInkSurface.drawing)) ? DisplayMethodArea.UFast : DisplayMethodArea.Content
    }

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
                model: ["PEN", "ERASER", "UNDO", "CLEAR", "SIDEBAR", root.autoSendPaused?"AUTO OFF":"AUTO ON", "SEND NOW", "STATUS"]
                Rectangle {
                    required property string modelData
                    width: 96 * unit
                    height: 44 * unit
                    color: ((modelData === "PEN" && activeTool === "pen") || (modelData === "ERASER" && activeTool === "eraser") || toolTap.pressed) ? ink : paper
                    border.color: ink; border.width: 2 * unit
                    Text { anchors.centerIn: parent; text: modelData; color: parent.color === ink ? paper : ink; font.family: "Noto Mono"; font.pixelSize: 13 * unit; font.bold: true }
                    MouseArea {
                        id: toolTap; anchors.fill: parent
                        onClicked: {
                            if (modelData === "PEN") activeTool = "pen"
                            else if (modelData === "ERASER") activeTool = "eraser"
                            else if (modelData === "UNDO") root.undoStroke()
                            else if (modelData.indexOf("AUTO ")===0) root.toggleAutoSend()
                            else if (modelData === "SEND NOW") {idleTimer.stop();root.submitIfIdle()}
                            else if (modelData === "CLEAR") root.clearPage()
                            else if (modelData === "SIDEBAR") { replyOnRight = !replyOnRight; Qt.callLater(root.redraw) }
                            else root.openStatus()
                            persistState()
                        }
                    }
                }
            }
        }

        Text {
            anchors.right: exitButton.left; anchors.rightMargin: 18 * unit
            anchors.verticalCenter: parent.verticalCenter
            text: busy ? "THINKING" : (autoSendPaused ? "PAUSED" : "")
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
            visible: !root.nativeInkEnabled
            antialiasing: true
            function drawLine(context, tool, first, second) {
                context.strokeStyle = tool === "eraser" ? root.paper : root.ink
                context.lineWidth = (tool === "eraser" ? 18 : 3.2) * root.unit
                context.lineCap = "round"
                context.lineJoin = "round"
                context.beginPath()
                context.moveTo(first.x * width, first.y * height)
                context.lineTo(second.x * width + (first.x === second.x && first.y === second.y ? 0.1 : 0), second.y * height + (first.x === second.x && first.y === second.y ? 0.1 : 0))
                context.stroke()
            }
            onPaint: {
                var context = getContext("2d")
                if (root.fullRedrawPending) {
                    root.fullRedrawPending = false
                    root.pendingSegments = []
                    context.clearRect(0, 0, width, height)
                    context.fillStyle = root.paper
                    context.fillRect(0, 0, width, height)
                    var rows = root.strokes.slice(0)
                    if (root.currentStroke) rows.push(root.currentStroke)
                    for (var s = 0; s < rows.length; s++) {
                        var stroke = rows[s]
                        if (!stroke.points || stroke.points.length < 1) continue
                        for (var p = 1; p < stroke.points.length; p++) drawLine(context, stroke.tool, stroke.points[p - 1], stroke.points[p])
                        if (stroke.points.length === 1) drawLine(context, stroke.tool, stroke.points[0], stroke.points[0])
                    }
                } else {
                    var segments = root.pendingSegments
                    root.pendingSegments = []
                    for (var segmentIndex = 0; segmentIndex < segments.length; segmentIndex++) {
                        var segment = segments[segmentIndex]
                        drawLine(context, segment.tool, segment.first, segment.second)
                    }
                }
            }
        }
        MouseArea {
            id: penInput
            anchors.fill: parent
            enabled: !root.nativeInkEnabled
            preventStealing: true
            hoverEnabled: true
            onPressed: function(mouse) {
                if (mouse.source !== Qt.MouseEventNotSynthesized) {
                    mouse.accepted = false
                    return
                }
                root.beginStroke(mouse.x, mouse.y)
            }
            onPositionChanged: function(mouse) {
                if (pressed) root.extendStroke(mouse.x, mouse.y)
            }
            onReleased: root.finishStroke()
            onCanceled: root.finishStroke()
        }
        Connections {
            target: root.nativeInkSurface
            ignoreUnknownSignals: true
            function onStrokeStarted() { idleTimer.stop() }
            function onStrokeFinished(stroke) { root.acceptNativeStroke(stroke) }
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

    Rectangle {
        id: statusOverlay
        anchors.fill: parent
        visible: statusModalVisible
        z: 2000
        color: "#f1f0ea"
        MouseArea { anchors.fill: parent }

        Rectangle {
            anchors.centerIn: parent
            width: Math.min(parent.width - 80 * unit, 980 * unit)
            height: Math.min(parent.height - 80 * unit, 900 * unit)
            color: paper
            border.color: ink
            border.width: 3 * unit

            Text {
                anchors.left: parent.left; anchors.leftMargin: 42 * unit
                anchors.top: parent.top; anchors.topMargin: 34 * unit
                text: "CONVERSATION STATUS"
                color: ink
                font.family: "Noto Serif"; font.pixelSize: 30 * unit; font.weight: Font.DemiBold
            }

            Column {
                anchors.left: parent.left; anchors.right: parent.right
                anchors.leftMargin: 42 * unit; anchors.rightMargin: 42 * unit
                anchors.top: parent.top; anchors.topMargin: 105 * unit
                spacing: 12 * unit

                Item {
                    width: parent.width; height: 52 * unit
                    Text {
                        anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                        text: "MODEL"; color: muted
                        font.family: "Noto Mono"; font.pixelSize: 14 * unit; font.bold: true
                    }
                    Row {
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        spacing: 10 * unit
                        Repeater {
                            model: ["gpt-5.6-luna", "gpt-5.6-terra", "gpt-5.6-sol"]
                            Rectangle {
                                required property string modelData
                                width: 188 * unit; height: 44 * unit
                                color: selectedModel === modelData ? ink : paper
                                border.color: ink; border.width: 2 * unit
                                opacity: conversationBusy ? 0.4 : 1.0
                                Text {
                                    anchors.centerIn: parent; text: modelData.replace("gpt-5.6-", "").toUpperCase()
                                    color: parent.color === ink ? paper : ink
                                    font.family: "Noto Mono"; font.pixelSize: 13 * unit; font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent; enabled: !conversationBusy
                                    onClicked: root.updateSettings(modelData, selectedServiceTier)
                                }
                            }
                        }
                    }
                }

                Item {
                    width: parent.width; height: 52 * unit
                    Text {
                        anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                        text: "SERVICE TIER"; color: muted
                        font.family: "Noto Mono"; font.pixelSize: 14 * unit; font.bold: true
                    }
                    Row {
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        spacing: 10 * unit
                        Repeater {
                            model: [
                                { value: "normal", label: "NORMAL" },
                                { value: "fast", label: "FAST / PRIORITY" }
                            ]
                            Rectangle {
                                required property var modelData
                                width: 287 * unit; height: 44 * unit
                                color: selectedServiceTier === modelData.value ? ink : paper
                                border.color: ink; border.width: 2 * unit
                                opacity: conversationBusy ? 0.4 : 1.0
                                Text {
                                    anchors.centerIn: parent; text: modelData.label
                                    color: parent.color === ink ? paper : ink
                                    font.family: "Noto Mono"; font.pixelSize: 13 * unit; font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent; enabled: !conversationBusy
                                    onClicked: root.updateSettings(selectedModel, modelData.value)
                                }
                            }
                        }
                    }
                }

                Item {
                    width: parent.width; height: 52 * unit
                    Text {
                        anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                        text: "SEND AFTER (SECONDS)"; color: muted
                        font.family: "Noto Mono"; font.pixelSize: 14 * unit; font.bold: true
                    }
                    Row {
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        spacing: 10 * unit
                        Repeater {
                            model: [1, 2, 3, 4, 5]
                            Rectangle {
                                required property int modelData
                                width: 66 * unit; height: 44 * unit
                                color: idleDelaySeconds === modelData ? ink : paper
                                border.color: ink; border.width: 2 * unit
                                Text {
                                    anchors.centerIn: parent; text: String(modelData)
                                    color: parent.color === ink ? paper : ink
                                    font.family: "Noto Mono"; font.pixelSize: 14 * unit; font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        idleDelaySeconds = modelData
                                        persistState()
                                    }
                                }
                            }
                        }
                    }
                }

                Repeater {
                    model: [
                        { label: "CONTEXT USED", value: statsLoading ? "refreshing..." : ((statsContextLimit > 0 ? (100 * statsContextTokens / statsContextLimit).toFixed(1) : "0.0") + "%   " + statsContextTokens + " / " + statsContextLimit + " tokens") },
                        { label: "CONTEXT WINDOW", value: statsContextLimit + " tokens (standard)" },
                        { label: "LAST ROUTING", value: statsLastServiceTier },
                        { label: "INK RENDERER", value: nativeInkEnabled ? "native painted surface" : "QML Canvas fallback" },
                        { label: "COMPACTIONS", value: String(statsCompactions) },
                        { label: "TURNS", value: String(statsTurns) }
                    ]
                    Item {
                        required property var modelData
                        width: parent.width; height: 48 * unit
                        Text {
                            anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                            width: 245 * unit
                            text: modelData.label
                            color: muted
                            font.family: "Noto Mono"; font.pixelSize: 14 * unit; font.bold: true
                        }
                        Text {
                            anchors.left: parent.left; anchors.leftMargin: 255 * unit
                            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                            text: modelData.value
                            color: ink
                            elide: Text.ElideRight
                            font.family: "Noto Mono"; font.pixelSize: 17 * unit
                        }
                        Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1 * unit; color: line }
                    }
                }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom; anchors.bottomMargin: 34 * unit
                spacing: 14 * unit
                Repeater {
                    model: ["COMPACT", "CLEAR CHAT", "PROMPT", "CLOSE"]
                    Rectangle {
                        required property string modelData
                        width: modelData === "CLEAR CHAT" ? 174 * unit : 150 * unit
                        height: 50 * unit
                        color: modalTap.pressed ? paper : ink
                        border.color: ink; border.width: 2 * unit
                        opacity: conversationBusy && modelData !== "CLOSE" ? 0.4 : 1.0
                        Text {
                            anchors.centerIn: parent; text: modelData
                            color: parent.color === ink ? paper : ink
                            font.family: "Noto Mono"; font.pixelSize: 13 * unit; font.bold: true
                        }
                        MouseArea {
                            id: modalTap; anchors.fill: parent
                            enabled: !conversationBusy || modelData === "CLOSE"
                            onClicked: {
                                if (modelData === "CLOSE") {
                                    statusModalVisible = false
                                    root.fullRefresh("inkling status closed")
                                    root.armIdle()
                                } else if (modelData === "COMPACT") {
                                    conversationBusy = true
                                    statusText = "compacting"
                                    endpoint.sendMessage(4, "compact")
                                } else if (modelData === "CLEAR CHAT") {
                                    conversationBusy = true
                                    statusText = "clearing conversation"
                                    endpoint.sendMessage(5, "clear")
                                } else {
                                    conversationBusy = true
                                    endpoint.sendMessage(6, "prompt")
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        id: promptOverlay
        anchors.fill: parent
        visible: promptModalVisible
        z: 2100
        color: "#f1f0ea"
        MouseArea { anchors.fill: parent }

        Rectangle {
            anchors.centerIn: parent
            width: Math.min(parent.width - 70 * unit, 1050 * unit)
            height: Math.min(parent.height - 70 * unit, 1000 * unit)
            color: paper
            border.color: ink
            border.width: 3 * unit

            Text {
                anchors.left: parent.left; anchors.leftMargin: 38 * unit
                anchors.top: parent.top; anchors.topMargin: 28 * unit
                text: "SYSTEM PROMPT"
                color: ink
                font.family: "Noto Serif"; font.pixelSize: 29 * unit; font.weight: Font.DemiBold
            }
            Flickable {
                anchors.left: parent.left; anchors.right: parent.right
                anchors.top: parent.top; anchors.bottom: promptClose.top
                anchors.leftMargin: 38 * unit; anchors.rightMargin: 38 * unit
                anchors.topMargin: 88 * unit; anchors.bottomMargin: 24 * unit
                contentWidth: width
                contentHeight: Math.max(height, promptText.paintedHeight)
                clip: true
                Text {
                    id: promptText
                    width: parent.width
                    text: promptContents
                    textFormat: Text.PlainText
                    wrapMode: Text.WordWrap
                    color: ink
                    font.family: "Noto Serif"; font.pixelSize: 20 * unit
                    lineHeight: 1.18
                }
            }
            Rectangle {
                id: promptClose
                anchors.right: parent.right; anchors.rightMargin: 38 * unit
                anchors.bottom: parent.bottom; anchors.bottomMargin: 28 * unit
                width: 150 * unit; height: 50 * unit
                color: promptCloseTap.pressed ? paper : ink
                border.color: ink; border.width: 2 * unit
                Text { anchors.centerIn: parent; text: "CLOSE"; color: parent.color === ink ? paper : ink; font.family: "Noto Mono"; font.pixelSize: 13 * unit; font.bold: true }
                MouseArea {
                    id: promptCloseTap; anchors.fill: parent
                    onClicked: {
                        promptModalVisible = false
                        root.fullRefresh("inkling prompt closed")
                    }
                }
            }
        }
    }
}
