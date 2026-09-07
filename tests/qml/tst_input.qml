import QtQuick 2.15
import QtTest 1.2
import "../../src/shared/qml" as Shared

Rectangle {
    id:stage;width:1872;height:1404;color:"white"
    Shared.OnScreenKeyboard {id:keyboard;width:parent.width;height:470;anchors.bottom:parent.bottom}
    Shared.TextComposer {id:composer;width:1000;height:160}
    SignalSpy {id:textSpy;target:keyboard;signalName:"textRequested"}
    SignalSpy {id:keySpy;target:keyboard;signalName:"keyRequested"}
    TestCase {
        name:"InputBehavior";when:windowShown
        function init() {
            keyboard.resetModifiers();keyboard.symbolLayer=false;keyboard.terminalMode=false;keyboard.macros=[]
            composer.text="";composer.cursorPosition=0
            textSpy.clear();keySpy.clear()
        }
        function click(action) {
            var key=findChild(keyboard,"key_"+action)
            verify(key!==null,"Missing key "+action)
            mouseClick(key,key.width/2,key.height/2)
        }
        function test_ascii() {
            var chars={}
            for(var layer=0;layer<2;layer++) {
                keyboard.symbolLayer=!!layer;wait(10)
                for(var c=33;c<=126;c++) {
                    var value=String.fromCharCode(c), key=findChild(keyboard,"key_"+value)
                    if(key){chars[value]=true;chars[keyboard.shifted(value)]=true}
                }
            }
            for(var x=33;x<=126;x++)verify(chars[String.fromCharCode(x)],"Missing ASCII "+x)
        }
        function test_shift_punctuation_and_lock() {
            click("shift");click("1");compare(textSpy.signalArguments[0][0],"!")
            verify(!keyboard.shiftHeld)
            click("shift");click("shift");verify(keyboard.shiftLocked)
            click("a");click("b");compare(textSpy.signalArguments[1][0],"A");compare(textSpy.signalArguments[2][0],"B")
            click("shift");verify(!keyboard.shiftHeld)
        }
        function test_repeat_and_release() {
            var key=findChild(keyboard,"key_backspace")
            mousePress(key,key.width/2,key.height/2);wait(900);mouseRelease(key,key.width/2,key.height/2)
            verify(keySpy.count>=4)
            var count=keySpy.count;wait(200);compare(keySpy.count,count)
        }
        function test_stable_geometry() {
            var enter=findChild(keyboard,"key_submit"),before=enter.mapToItem(keyboard,0,0).y
            keyboard.symbolLayer=true;wait(20)
            enter=findChild(keyboard,"key_submit")
            compare(enter.mapToItem(keyboard,0,0).y,before)
            verify(before+enter.height<=keyboard.height)
            keyboard.terminalMode=true;wait(20)
            enter=findChild(keyboard,"key_enter")
            verify(enter.mapToItem(keyboard,0,0).y+enter.height<=keyboard.height)
        }
        function test_editing() {
            composer.insert("ac");composer.key("left",false,false,false);composer.insert("b")
            compare(composer.text,"abc")
            composer.edit("selectAll");composer.insert("new");compare(composer.text,"new")
            composer.edit("undo");verify(composer.text!=="new")
        }
        function test_unicode() {
            var values=["😀","e\u0301","👨‍👩‍👧‍👦","👍🏽","🇺🇸"]
            for(var i=0;i<values.length;i++) {
                composer.text="a"+values[i];composer.cursorPosition=composer.text.length
                composer.key("backspace",false,false,false);compare(composer.text,"a")
                composer.text=values[i]+"b";composer.cursorPosition=0
                composer.key("delete",false,false,false);compare(composer.text,"b")
            }
        }
        function test_modified_terminal_key() {
            keyboard.terminalMode=true;wait(20)
            click("ctrl");click("c")
            compare(textSpy.signalArguments[0][0],"c");compare(textSpy.signalArguments[0][1],true)
            verify(!keyboard.ctrlHeld)
        }
    }
}
