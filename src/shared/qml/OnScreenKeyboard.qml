import QtQuick 2.15

Rectangle {
    id: keyboard
    property real unitScale: 1
    property bool terminalMode: false
    property string submitLabel: "SEND"
    property bool submitEnabled: true
    property var macros: []
    property color ink: "#171713"
    property color paper: "#ffffff"
    property color rule: "#777770"
    property color soft: "#eeeee9"
    property bool ctrlHeld: false
    property bool altHeld: false
    property bool shiftHeld: false
    property bool ctrlLocked: false
    property bool altLocked: false
    property bool shiftLocked: false
    property bool symbolLayer: false
    property int repeatDelay: 450
    property int repeatInterval: 80
    property string lastModifier: ""
    property double lastModifierAt: 0
    readonly property real gap: 7 * unitScale
    readonly property real rowHeight: (rows.height - gap * 5) / 6

    signal textRequested(string value, bool ctrl, bool alt)
    signal keyRequested(string value, bool ctrl, bool alt, bool shift)
    signal editingRequested(string action)
    signal macroRequested(var macro)
    signal submitRequested
    signal cancelRequested

    function clearTransientModifiers() {
        ctrlHeld = ctrlLocked; altHeld = altLocked; shiftHeld = shiftLocked
    }
    function resetModifiers() {
        ctrlLocked=false; altLocked=false; shiftLocked=false
        clearTransientModifiers(); lastModifier=""
    }
    function toggleModifier(name) {
        var now=Date.now(), held=name+"Held", locked=name+"Locked"
        if (keyboard[locked]) { keyboard[locked]=false; keyboard[held]=false }
        else if (lastModifier===name && now-lastModifierAt<450) {
            keyboard[locked]=true; keyboard[held]=true
        } else keyboard[held]=!keyboard[held]
        lastModifier=name; lastModifierAt=now
    }
    function shifted(value) {
        var map={"1":"!","2":"@","3":"#","4":"$","5":"%","6":"^","7":"&","8":"*","9":"(","0":")","-":"_","=":"+","[":"{","]":"}","\\":"|",";":":",",":"<",".":">","/":"?"}
        map[String.fromCharCode(39)]=String.fromCharCode(34)
        map[String.fromCharCode(96)]=String.fromCharCode(126)
        return map[value] || value.toUpperCase()
    }
    function emitText(value) {
        textRequested(shiftHeld ? shifted(value) : value, ctrlHeld, altHeld)
        clearTransientModifiers(); lastModifier=""
    }
    function emitKey(value) {
        keyRequested(value, ctrlHeld, altHeld, shiftHeld)
        // Repeated navigation retains a locked modifier, not an accidental latch.
        clearTransientModifiers(); lastModifier=""
    }
    function characters(value) {
        return value.split("").map(function(c){return {value:c, weight:1}})
    }
    function action(label, value, weight) {return {label:label, action:value, weight:weight||1}}
    function active(value) {
        return (value==="shift"&&shiftHeld)||(value==="ctrl"&&ctrlHeld)||
               (value==="alt"&&altHeld)||(value==="symbol"&&symbolLayer)
    }
    function locked(value) {
        return (value==="shift"&&shiftLocked)||(value==="ctrl"&&ctrlLocked)||(value==="alt"&&altLocked)
    }
    function trigger(key) {
        if (key.value !== undefined) {emitText(key.value);return}
        var a=key.action
        if(a==="shift"||a==="ctrl"||a==="alt")toggleModifier(a)
        else if(a==="symbol")symbolLayer=!symbolLayer
        else if(a==="space") {
            if(terminalMode&&ctrlHeld)emitKey("space");else emitText(" ")
        }
        else if(a==="submit") {if(submitEnabled)submitRequested()}
        else if(a==="cancel")cancelRequested()
        else if(a==="newline")textRequested("\n",false,false)
        else if(a.indexOf("edit:")===0)editingRequested(a.slice(5))
        else emitKey(a)
    }
    onVisibleChanged: if(!visible)resetModifiers()
    color: soft; border.color: rule

    component Key: Rectangle {
        required property var keyData
        property bool repeating: false
        readonly property bool repeatable: ["backspace","delete","left","right","up","down"].indexOf(keyData.action)>=0
        objectName: "key_" + (keyData.action || keyData.value)
        height: keyboard.rowHeight
        enabled: keyData.action!=="submit" || keyboard.submitEnabled
        opacity: enabled?1:0.45
        color: tap.pressed || keyboard.active(keyData.action) || keyData.action==="submit" ? keyboard.ink : keyboard.paper
        border.color: keyboard.rule
        radius: 3*keyboard.unitScale
        Text {
            anchors.centerIn:parent
            text: (keyData.value!==undefined ? (keyboard.shiftHeld?keyboard.shifted(keyData.value):keyData.value) : keyData.label) +
                  (keyboard.locked(keyData.action)?" •":"")
            font.family:"Noto Sans Mono"
            font.pixelSize:(keyData.value!==undefined?27:16)*keyboard.unitScale
            font.bold:true
            color:parent.color===keyboard.ink?keyboard.paper:keyboard.ink
        }
        Timer {
            id:repeatTimer;interval:repeating?keyboard.repeatInterval:keyboard.repeatDelay;repeat:true
            onTriggered: { repeating=true; keyboard.trigger(keyData) }
        }
        MouseArea {
            id:tap;anchors.fill:parent
            onPressed: {repeating=false;keyboard.trigger(keyData);if(repeatable)repeatTimer.start()}
            onReleased:repeatTimer.stop()
            onCanceled:repeatTimer.stop()
        }
        onVisibleChanged: if(!visible)repeatTimer.stop()
        onEnabledChanged: if(!enabled)repeatTimer.stop()
    }
    Rectangle {
        id:macroRail
        anchors.left:parent.left;anchors.top:parent.top;anchors.bottom:parent.bottom
        width:visible?132*unitScale:0
        visible:keyboard.terminalMode&&keyboard.macros.length>0
        color:soft
        Column {
            anchors.fill:parent;anchors.margins:12*unitScale;spacing:keyboard.gap
            Repeater {
                model:keyboard.macros
                Rectangle {
                    required property var modelData
                    width:parent.width
                    height:(macroRail.height-24*unitScale-keyboard.gap*Math.max(0,keyboard.macros.length-1))/Math.max(1,keyboard.macros.length)
                    color:macroTap.pressed?ink:paper;border.color:rule;radius:3*unitScale
                    Text {anchors.centerIn:parent;text:modelData.label;color:parent.color===ink?paper:ink;font.family:"Noto Sans Mono";font.pixelSize:16*unitScale;font.bold:true}
                    MouseArea {id:macroTap;anchors.fill:parent;onClicked:keyboard.macroRequested(modelData)}
                }
            }
        }
    }
    Column {
        id:rows
        anchors.left:macroRail.right;anchors.right:parent.right;anchors.top:parent.top;anchors.bottom:parent.bottom
        anchors.margins:12*unitScale;spacing:keyboard.gap
        Repeater {
            model: [
                terminalMode
                    ? [action("HOME","home"),action("PGUP","pageup"),action("←","left"),action("↑","up"),action("↓","down"),action("→","right"),action("PGDN","pagedown"),action("END","end"),action("DEL","delete")]
                    : [action("←","left"),action("→","right"),action("SELECT ALL","edit:selectAll",1.6),action("CUT","edit:cut"),action("COPY","edit:copy"),action("PASTE","edit:paste"),action("UNDO","edit:undo"),action("REDO","edit:redo")],
                characters(symbolLayer?"1234567890-=":"1234567890"),
                characters(symbolLayer?"[]{}()<>/\\|":"qwertyuiop"),
                characters(symbolLayer?"!@#$%^&*_:;":"asdfghjkl"),
                characters(symbolLayer?String.fromCharCode(96,126,39,34)+"?.,+-=/":"zxcvbnm,.'?"),
                terminalMode
                    ? [action("ESC","escape"),action("CTRL","ctrl"),action("ALT","alt"),action("SHIFT","shift",1.2),action("SYM","symbol"),action("TAB","tab"),action("SPACE","space",2.5),action("BKSP","backspace",1.3),action("ENTER","enter",1.5)]
                    : [action("SHIFT","shift",1.2),action("SYM","symbol"),action("SPACE","space",3),action("BKSP","backspace",1.2),action("NEWLINE","newline",1.4),action("HIDE","cancel"),action(submitLabel,"submit",1.5)]
            ]
            Row {
                required property var modelData
                readonly property real weights: modelData.reduce(function(n,k){return n+k.weight},0)
                width:rows.width;height:keyboard.rowHeight;spacing:keyboard.gap
                Repeater {
                    model:parent.modelData
                    Key {
                        required property var modelData
                        keyData:modelData
                        width:(rows.width-keyboard.gap*(parent.modelData.length-1))*keyData.weight/parent.weights
                    }
                }
            }
        }
    }
}
