import QtQuick 2.15
import QtTest 1.2
Rectangle {
    id:stage;width:1872;height:1404
    property var ghostBuster:({forceClearNow:function(reason){}})
    TestCase {
        name:"TabletApps";when:windowShown
        function test_inkling() {
            var component=Qt.createComponent("../../build/inkling-qa/Main.qml")
            compare(component.status,Component.Ready,component.errorString())
            var ink=createTemporaryObject(component,stage,{width:1872,height:1404})
            verify(ink!==null);compare(ink.idleDelaySeconds,5);compare(ink.autoSendPaused,false)
            ink.restored=true;ink.autoSendPaused=true
            ink.strokes=[{tool:"pen",points:[{x:0.1,y:0.1},{x:0.3,y:0.4}]},{tool:"pen",points:[{x:0.6,y:0.5}]}]
            ink.undoStroke();compare(ink.strokes.length,1);verify(ink.dirty)
            ink.idleDelaySeconds=1;ink.armIdle();wait(1150);verify(!ink.busy)
            ink.submitIfIdle();verify(ink.busy);compare(ink.lastSubmittedRevision,ink.revision)
            ink.busy=false;ink.clearPage();compare(ink.strokes.length,0)
            wait(100);grabImage(ink).save("build/inkling-qa/input.png")
        }
        function test_paperterm() {
            var component=Qt.createComponent("../../build/paperterm-qa/Main.qml")
            compare(component.status,Component.Ready,component.errorString())
            var term=createTemporaryObject(component,stage,{width:1872,height:1404})
            verify(term!==null);term.profilesLoaded=true;term.startProfile("fixture")
            compare(term.lastProfileId,"fixture");verify(term.connectionPending)
            term.startProfile("duplicate");compare(term.lastProfileId,"fixture")
            term.sessionActive=true;term.hasTerminalFrame=true;term.connectionPending=false
            term.terminalText="SYNTHETIC TERMINAL · NO CONNECTION\n$ echo hello\nhello\n$ "
            var before=term.visualChanges;term.sendText("x");compare(term.visualChanges,before)
            term.keyboardVisible=false;wait(100);grabImage(term).save("build/paperterm-qa/rail.png")
            term.keyboardVisible=true;wait(100);grabImage(term).save("build/paperterm-qa/keyboard.png")
            term.disconnectSession();verify(!term.sessionActive);compare(term.lastProfileId,"fixture")
        }
    }
}
