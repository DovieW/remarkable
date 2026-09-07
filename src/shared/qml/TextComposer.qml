import QtQuick 2.15

Item {
    id: composer
    property alias text: editor.text
    property alias cursorPosition: editor.cursorPosition
    property alias selectionStart: editor.selectionStart
    property alias selectionEnd: editor.selectionEnd
    property real pixelSize: 24
    property color ink: "#171713"
    property string placeholder: "Write a message…"
    property var navigation:null
    Component.onCompleted: {
        try {navigation=Qt.createQmlObject('import net.asivery.TextTools 1.0; TextNavigation {}',composer,"textNavigation")}
        catch(error) {navigation=null} // Older adapters retain the tested QML fallback.
    }
    signal edited
    signal submitted
    signal dismissed
    function activate() {editor.forceActiveFocus();Qt.inputMethod.hide()}
    Connections {
        target:Qt.inputMethod
        function onVisibleChanged() {
            // AppLoad otherwise raises its native keyboard over the app's own
            // semantic keyboard when TextEdit receives focus on the tablet.
            if(Qt.inputMethod.visible&&composer.visible&&editor.activeFocus)Qt.inputMethod.hide()
        }
    }
    function insert(value) {
        if (text.length-(editor.selectionEnd-editor.selectionStart)+value.length>16384)return
        var start=editor.selectionStart
        if(editor.selectionEnd>start)editor.remove(start,editor.selectionEnd)
        editor.insert(start,value);editor.cursorPosition=start+value.length
        activate()
    }
    function codePointAt(pos) {
        var a=text.charCodeAt(pos), b=text.charCodeAt(pos+1)
        return a>=0xd800&&a<=0xdbff&&b>=0xdc00&&b<=0xdfff ? ((a-0xd800)*1024+b-0xdc00+0x10000) : a
    }
    function codePointBefore(pos) {
        var p=pos-1
        if(p>0&&text.charCodeAt(p)>=0xdc00&&text.charCodeAt(p)<=0xdfff)p--
        return p
    }
    function extending(c) {
        return (c>=0x300&&c<=0x36f)||(c>=0x1ab0&&c<=0x1aff)||
               (c>=0x1dc0&&c<=0x1dff)||(c>=0x20d0&&c<=0x20ff)||
               (c>=0xfe00&&c<=0xfe0f)||(c>=0xfe20&&c<=0xfe2f)||
               (c>=0x1f3fb&&c<=0x1f3ff)||(c>=0xe0100&&c<=0xe01ef)
    }
    function previous(pos) {
        if(navigation)return navigation.boundary(text,pos,false)
        if(pos<=0)return 0
        var p=codePointBefore(pos), c=codePointAt(p)
        while(p>0&&extending(c)){p=codePointBefore(p);c=codePointAt(p)}
        while(p>0&&codePointAt(codePointBefore(p))===0x200d) {
            p=codePointBefore(codePointBefore(p))
            while(p>0&&extending(codePointAt(p)))p=codePointBefore(p)
        }
        if(c>=0x1f1e6&&c<=0x1f1ff&&p>0) {
            var prior=codePointBefore(p), pc=codePointAt(prior)
            if(pc>=0x1f1e6&&pc<=0x1f1ff)p=prior
        }
        return Math.max(0,p)
    }
    function next(pos) {
        if(navigation)return navigation.boundary(text,pos,true)
        if(pos>=text.length)return text.length
        var p=pos+(codePointAt(pos)>0xffff?2:1)
        while(p<text.length) {
            var c=codePointAt(p)
            if(extending(c))p+=c>0xffff?2:1
            else if(c===0x200d&&p+1<text.length){p++;p+=codePointAt(p)>0xffff?2:1}
            else break
        }
        var a=codePointAt(pos), b=codePointAt(p)
        if(a>=0x1f1e6&&a<=0x1f1ff&&b>=0x1f1e6&&b<=0x1f1ff)p+=2
        return p
    }
    function key(value, ctrl, alt, shift) {
        var pos=editor.cursorPosition, target=pos
        if(value==="backspace"||value==="delete") {
            if(editor.selectionStart!==editor.selectionEnd)editor.remove(editor.selectionStart,editor.selectionEnd)
            else if(value==="backspace")editor.remove(previous(pos),pos)
            else editor.remove(pos,next(pos))
        } else {
            if(value==="left")target=previous(pos)
            else if(value==="right")target=next(pos)
            else if(value==="home")target=pos===0?0:text.lastIndexOf("\n",pos-1)+1
            else if(value==="end"){target=text.indexOf("\n",pos);if(target<0)target=text.length}
            else if(value==="up"||value==="down")target=editor.positionAt(editor.cursorRectangle.x,editor.cursorRectangle.y+(value==="up"?-1:1)*editor.cursorRectangle.height)
            else if(value==="enter"){insert("\n");return}
            if(shift)editor.moveCursorSelection(target,TextEdit.SelectCharacters)
            else editor.cursorPosition=target
        }
        activate()
    }
    function edit(action) {
        if(action==="selectAll")editor.selectAll()
        else if(action==="copy")editor.copy()
        else if(action==="cut")editor.cut()
        else if(action==="paste")editor.paste()
        else if(action==="undo")editor.undo()
        else if(action==="redo")editor.redo()
        activate()
    }
    Flickable {
        id:viewport;anchors.fill:parent;clip:true
        contentWidth:width;contentHeight:Math.max(height,editor.contentHeight)
        boundsBehavior:Flickable.StopAtBounds
        TextEdit {
            id:editor;width:viewport.width;height:Math.max(viewport.height,contentHeight)
            textFormat:TextEdit.PlainText;wrapMode:TextEdit.Wrap
            inputMethodHints:Qt.ImhNoPredictiveText|Qt.ImhNoAutoUppercase
            font.family:"Noto Sans";font.pixelSize:composer.pixelSize
            color:composer.ink;selectionColor:"#333333";selectedTextColor:"white"
            selectByMouse:true;persistentSelection:true
            cursorDelegate:Rectangle {width:2;color:composer.ink;visible:editor.activeFocus}
            onTextChanged:composer.edited()
            onCursorPositionChanged:composer.edited()
            onCursorRectangleChanged: {
                if(cursorRectangle.y<viewport.contentY)viewport.contentY=cursorRectangle.y
                else if(cursorRectangle.y+cursorRectangle.height>viewport.contentY+viewport.height)
                    viewport.contentY=cursorRectangle.y+cursorRectangle.height-viewport.height
            }
            Keys.onPressed:function(event) {
                if((event.key===Qt.Key_Return||event.key===Qt.Key_Enter)&&(event.modifiers&Qt.ControlModifier)) {
                    composer.submitted();event.accepted=true
                } else if(event.key===Qt.Key_Escape){composer.dismissed();event.accepted=true}
            }
        }
        Text {visible:!editor.text.length;anchors.left:parent.left;anchors.top:parent.top;text:composer.placeholder;color:"#777770";font.family:"Noto Sans";font.pixelSize:composer.pixelSize}
    }
}
