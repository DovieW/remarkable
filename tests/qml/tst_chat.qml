import QtQuick 2.15
import QtTest 1.2

Rectangle {
    id:stage;width:1872;height:1404
    property var ghostBuster: ({forceClearNow:function(reason){}})
    property var chat:null
    TestCase {
        name:"ChatBehavior";when:windowShown
        function init() {
            var component=Qt.createComponent("../../build/input-qa/Main.qml")
            compare(component.status,Component.Ready,component.errorString())
            stage.chat=createTemporaryObject(component,stage,{width:1872,height:1404})
            verify(stage.chat!==null)
            chat.agents=[{id:"main",name:"Assistant"}]
            chat.sessions=[{session_key:"test-chat-one",title:"One",agent_id:"main",channel:"paperchat",run_status:"idle"},
                {session_key:"test-chat-two",title:"Two",agent_id:"main",channel:"paperchat",run_status:"idle"}]
            chat.selectSession(chat.sessions[0]);chat.openEditor("message","")
        }
        function test_draft_isolation() {
            chat.appendEditor("First draft")
            chat.selectSession(chat.sessions[1]);compare(chat.editorText,"")
            chat.appendEditor("Second draft")
            chat.selectSession(chat.sessions[0]);compare(chat.editorText,"First draft")
        }
        function test_stop_independent_of_send() {
            chat.appendEditor("Synthetic message");chat.submitInput()
            verify(chat.pendingActionId.length>0)
            chat.activateConversationAction("STOP")
            var kinds=Object.values(chat.pending).map(function(p){return p.kind})
            verify(kinds.indexOf("abort")>=0);verify(kinds.indexOf("send")>=0)
            chat.activateConversationAction("STOP");compare(Object.keys(chat.pending).length,2)
        }
        function test_late_ack_keeps_newer_draft() {
            chat.appendEditor("Original");chat.submitInput();var id=chat.pendingActionId
            chat.appendEditor(" plus newer writing")
            chat.actions=[{id:id,status:"processing"}];chat.updatePending()
            compare(chat.editorText,"Original plus newer writing")
        }
        function test_ack_clears_only_sent_conversation() {
            chat.appendEditor("Original");chat.submitInput();var id=chat.pendingActionId
            chat.selectSession(chat.sessions[1]);chat.appendEditor("Untouched")
            chat.actions=[{id:id,status:"processing"}];chat.updatePending()
            compare(chat.editorText,"Untouched");compare(chat.drafts["test-chat-one"].text,"")
        }
        function test_failed_send_keeps_draft() {
            chat.appendEditor("Retain me");chat.submitInput()
            chat.actions=[{id:chat.pendingActionId,status:"failed",detail:"Offline"}];chat.updatePending()
            compare(chat.editorText,"Retain me");compare(chat.pendingActionId,"")
        }
        function test_loaded_draft_does_not_overwrite_edit() {
            chat.appendEditor("New local edit")
            chat.applyDrafts(JSON.stringify({"test-chat-one":{text:"Old persisted draft",cursor:1,revision:1}}))
            compare(chat.editorText,"New local edit")
        }
        function test_render() {
            chat.appendEditor("A message with a real insertion cursor, selection, and undo.")
            chat.messages=[{id:"fixture",role:"assistant",body:"Synthetic conversation. This test has no network access.",status:"complete"}]
            wait(150);var shot=grabImage(chat);verify(shot.width>0);shot.save("build/input-qa/chat.png")
        }
        function historyRows() {
            var rows=[]
            for(var i=0;i<100;i++)rows.push({id:"message-"+i,role:i%2?"user":"assistant",
                body:("Message "+i+". A variable length paragraph for scroll testing. ").repeat(1+i%13),status:"complete"})
            return rows
        }
        function snapshot(rows) {
            chat.applySnapshot(JSON.stringify({agents:chat.agents,sessions:chat.sessions,
                selected_session_key:chat.selectedSession,messages:rows,actions:[]}))
        }
        function test_sticky_bottom_layout_and_updates() {
            var list=findChild(chat,"messageList"),rows=historyRows()
            snapshot(rows);tryCompare(list,"atYEnd",true)
            chat.keyboardVisible=false;wait(100);verify(list.atYEnd)
            chat.openEditor("message","");wait(100);verify(list.atYEnd)
            chat.appendEditor("Send fixture");chat.submitInput();wait(100);verify(list.atYEnd)
            rows.push({id:"reply",role:"assistant",body:"Streaming reply. ".repeat(200),status:"complete"})
            snapshot(rows);wait(100);verify(list.atYEnd)
            rows[100].body+="More reply. ".repeat(200);snapshot(rows);wait(100);verify(list.atYEnd)
            chat.width=1404;chat.height=1872;wait(100);verify(list.atYEnd)
        }
        function test_reading_anchor_and_latest_button() {
            var list=findChild(chat,"messageList"),button=findChild(chat,"scrollToBottom"),rows=historyRows()
            snapshot(rows);wait(100)
            chat.followLatest=false;list.positionViewAtIndex(35,ListView.Beginning);wait(100)
            var before=chat.readingAnchor();verify(before!==null);verify(button.visible)
            rows[99].body+="An updated reply. ".repeat(100);snapshot(rows);wait(100)
            var after=chat.readingAnchor();compare(after.id,before.id);verify(Math.abs(after.offset-before.offset)<2)
            verify(button.y>=list.y);verify(button.y+button.height<=list.y+list.height)
            mouseClick(button);wait(100);verify(list.atYEnd);verify(chat.followLatest);verify(!button.visible)
        }
        function test_drag_stops_following() {
            var list=findChild(chat,"messageList")
            snapshot(historyRows());wait(100);verify(chat.followLatest)
            mousePress(list,100,60)
            for(var y=80;y<260;y+=20)mouseMove(list,100,y,20)
            mouseRelease(list,100,260)
            tryCompare(list,"moving",false);verify(!chat.followLatest);verify(!list.atYEnd)
            verify(findChild(chat,"scrollToBottom").visible)
        }
    }
}
