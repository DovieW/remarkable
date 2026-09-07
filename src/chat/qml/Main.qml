import QtQuick 2.15
import net.asivery.AppLoad 1.0
import net.asivery.ApploadUtils
import xofm.libs.ghostbuster 1.0

Rectangle {
    id: root
    color: "#ffffff"
    focus: true
    signal close
    function unloading() { flushDraft(); endpoint.terminate() }

    readonly property color ink: "#171713"
    readonly property color muted: "#68665f"
    readonly property color line: "#d8d5ca"
    readonly property color soft: "#eeeee9"
    readonly property color accent: "#c84c2d"
    readonly property real unit: Math.max(0.65, Math.min(width / 1872, height / 1404))

    property var agents: []
    property var sessions: []
    property var messages: []
    property var actions: []
    property string selectedSession: ""
    property string selectedTitle: "Chat"
    property string selectedAgent: ""
    property bool conversationOpen: false
    property string listMode: "inbox"
    property bool keyboardVisible: false
    property string inputMode: "message"
    property alias editorText: composer.text
    readonly property string draftText: (drafts[selectedSession] || {}).text || ""
    property var drafts: ({})
    property var pending: ({})
    property bool restoringEditor: false
    property bool moreActions: false
    property bool newReply: false
    property bool diagnosticMode: false
    property double draftClock: Date.now()
    readonly property var selectedPending: pendingFor(selectedSession)
    property bool draftsLoaded: false
    property string searchText: ""
    property string statusText: "Connecting"
    readonly property string pendingActionId: selectedPending ? selectedPending.id : ""
    readonly property string pendingKind: selectedPending ? selectedPending.kind : ""
    readonly property string pendingLabel: selectedPending ? selectedPending.label : ""
    property string resultText: ""
    property bool resultError: false
    property var undoAction: null
    property int refreshWeight: 0
    property double lastBackAt: 0
    property string messageRevision: ""
    property bool followLatest: true
    property bool scrollScheduled: false

    function settleScroll() {
        if(!followLatest||scrollScheduled||messageList.moving)return
        scrollScheduled=true
        Qt.callLater(function(){
            scrollScheduled=false
            if(followLatest&&!messageList.moving){
                messageList.forceLayout()
                messageList.positionViewAtEnd()
                newReply=false
            }
        })
    }
    function scrollToBottom() {
        messageList.cancelFlick();followLatest=true;newReply=false;settleScroll()
    }
    function readingAnchor() {
        // Preserve a visible message, not the estimated offset of a virtual list.
        for(var y=0;y<messageList.height;y+=8){
            var index=messageList.indexAt(1,messageList.contentY+y)
            if(index>=0){
                var item=messageList.itemAtIndex(index)
                if(item)return {id:messages[index].id,index:index,offset:item.y-messageList.contentY}
            }
        }
        return null
    }

    function uuid() {
        var seed = Date.now().toString(16) + Math.floor(Math.random() * 0x7fffffff).toString(16)
        while (seed.length < 32) seed += Math.floor(Math.random() * 0xffffffff).toString(16)
        return seed.slice(0,8) + "-" + seed.slice(8,12) + "-4" + seed.slice(13,16) + "-a" + seed.slice(17,20) + "-" + seed.slice(20,32)
    }
    function post(value) { endpoint.sendMessage(2, JSON.stringify(value)) }
    function currentSession() {
        for (var i=0;i<sessions.length;i++) if (sessions[i].session_key===selectedSession) return sessions[i]
        return null
    }
    function pendingFor(session) {
        for(var id in pending)if(pending[id].session_key===session && pending[id].kind!=="abort")return pending[id]
        return null
    }
    function queueAction(value,label,undo) {
        if(value.kind!=="abort" && pendingFor(value.session_key))return false
        for(var id in pending)if(pending[id].session_key===value.session_key&&pending[id].kind===value.kind)return false
        var copy=Object.assign({},pending)
        copy[value.id]=Object.assign({},value,{label:label,accepted:false,draftRevision:(drafts[value.session_key]||{}).revision})
        pending=copy;resultText=label+"…";resultError=false;undoAction=undo||null
        post(value);return true
    }
    function rememberDraft() {
        if(restoringEditor||!selectedSession.length||inputMode!=="message")return
        var old=drafts[selectedSession]||{},copy=Object.assign({},drafts)
        copy[selectedSession]={text:editorText,cursor:composer.cursorPosition,
            revision:old.text===editorText?old.revision:++draftClock}
        drafts=copy;draftTimer.restart()
    }
    function flushDraft() {
        draftTimer.stop()
        if(!selectedSession.length||!drafts[selectedSession])return
        endpoint.sendMessage(4,JSON.stringify({session_key:selectedSession,draft:drafts[selectedSession]}))
    }
    function restoreDraft() {
        restoringEditor=true
        var d=drafts[selectedSession]||{text:"",cursor:0}
        editorText=d.text||"";composer.cursorPosition=Math.min(editorText.length,d.cursor||0)
        restoringEditor=false
    }
    function applyDrafts(contents) {
        try {
            var raw=JSON.parse(contents),incoming={}
            if(!raw||typeof raw!=="object"||Array.isArray(raw))throw new Error("invalid drafts")
            for(var name in raw){var d=raw[name];if(d&&typeof d.text==="string"&&typeof d.cursor==="number"&&typeof d.revision==="number")incoming[name]=d}
            var copy=Object.assign({},incoming,drafts)
            drafts=copy;draftsLoaded=true
            for(var key in incoming)draftClock=Math.max(draftClock,Number(incoming[key].revision)||0)
            if(inputMode==="message")restoreDraft()
        }catch(e){resultText="Could not restore drafts.";resultError=true}
    }
    function selectSession(item) {
        rememberDraft();flushDraft()
        selectedSession=item.session_key;selectedTitle=item.title;selectedAgent=item.agent_id
        conversationOpen=true;keyboardVisible=false;inputMode="message";moreActions=false
        followLatest=true;restoreDraft();messageRevision="";messages=[];newReply=false
        endpoint.sendMessage(1,selectedSession)
        post({id:uuid(),kind:"mark_read",session_key:selectedSession,value:true})
        ghostBuster.forceClearNow("chat open")
    }
    function returnToConversationList() {
        var now=Date.now();if(now-lastBackAt<700)return
        rememberDraft();flushDraft()
        lastBackAt=now;conversationOpen=false;keyboardVisible=false;moreActions=false;inputMode="message"
        selectedSession="";selectedTitle="Chat";selectedAgent="";messages=[];actions=[];messageRevision=""
        restoringEditor=true;editorText="";restoringEditor=false
        endpoint.sendMessage(1,"__list__")
        Qt.callLater(function(){ghostBuster.forceClearNow("chat list return")})
    }
    function visibleMessages(rows) {
        var result=[]
        for(var i=0;i<rows.length;i++){
            var current=rows[i],previous=result.length?result[result.length-1]:null
            if(current.role==="assistant"&&previous&&previous.role==="assistant"&&current.body===previous.body)continue
            result.push(current)
        }
        return result
    }
    function completionLabel(kind) {
        var labels={send:"Sent",create:"Created",rename:"Renamed",pin:"Updated",archive:"Updated",hide:"Removed",restore:"Restored",abort:"Stopped",retry:"Retried",regenerate:"Regenerated"}
        return labels[kind]||"Done"
    }
    function revisionFor(rows) {return JSON.stringify(rows)}
    function openEditor(mode,text) {
        if(inputMode==="message"){rememberDraft();flushDraft()}
        inputMode=mode;restoringEditor=true;editorText=text||"";restoringEditor=false
        if(mode==="new")selectedAgent=agents.length===1?agents[0].id:""
        keyboardVisible=true;composer.activate()
    }
    function submitInput() {
        var value=editorText.trim();if(!value.length)return
        if(inputMode==="search"){searchText=value;keyboardVisible=false;ghostBuster.forceClearNow("search");return}
        if(inputMode==="rename") {
            if(queueAction({id:uuid(),kind:"rename",session_key:selectedSession,title:value},"Renaming",null)){
                inputMode="message";restoreDraft();keyboardVisible=false
            }
            return
        }
        if(inputMode==="new") {
            if(!selectedAgent.length){resultText="Choose an agent first.";resultError=true;return}
            var key="paperchat:"+uuid()
            if(queueAction({id:uuid(),kind:"create",session_key:key,agent_id:selectedAgent,title:value},"Creating conversation",null)){
                selectedSession=key;selectedTitle=value;conversationOpen=true;keyboardVisible=false;inputMode="message"
                restoreDraft();messageRevision="";endpoint.sendMessage(1,key)
            }
            return
        }
        rememberDraft();flushDraft()
        if(queueAction({id:uuid(),kind:"send",session_key:selectedSession,message_id:uuid(),text:value},"Sending",null))scrollToBottom()
    }
    function filteredSessions() {
        var result=[],needle=searchText.toLowerCase()
        for(var i=0;i<sessions.length;i++){
            var item=sessions[i],matches=listMode==="removed"?!!item.hidden:listMode==="archived"?!item.hidden&&!!item.archived:!item.hidden&&!item.archived
            if(!matches)continue
            var searchable=[item.title,item.preview,item.agent_name,item.channel].join(" ").toLowerCase()
            if(needle.length&&searchable.indexOf(needle)<0)continue
            result.push(item)
        }
        return result
    }
    function channelLabel(value) {
        var labels={sms:"SMS",telegram:"Telegram",paperchat:"Chat",web:"Web",voice:"Call"}
        return labels[String(value).toLowerCase()]||String(value).replace(/[-_]+/g," ")
    }
    function sessionMeta(item) {
        var agent=String(item.agent_name||item.agent_id||"")
        var channel=channelLabel(item.channel)
        var count=Math.max(0,Number(item.message_count)||0)
        var messages=count===1?"1 message":count+" messages"
        return agent+(channel.length?"  ·  "+channel:"")+"  ·  "+messages+(item.run_status==="working"?"  ·  WORKING":"")
    }
    function lastUserMessage(status) {
        for(var i=messages.length-1;i>=0;i--)if(messages[i].role==="user"&&(!status||messages[i].status===status))return messages[i]
        return null
    }
    function contextualActions() {
        var item=currentSession(),result=[]
        if(!item)return result
        result.push(item.pinned?"UNPIN":"PIN");result.push("RENAME")
        result.push(item.archived?"RESTORE ARCHIVE":"ARCHIVE")
        result.push(item.hidden?"RESTORE":"REMOVE")
        if(item.run_status==="working")result.push("STOP")
        else {
            if(lastUserMessage("failed"))result.push("RETRY")
            if(lastUserMessage("complete"))result.push("REGENERATE")
        }
        return result
    }
    function activateConversationAction(label) {
        if(label==="MORE"){moreActions=!moreActions;return}
        if(label==="WRITE"){openEditor("message",draftText);return}
        if(label==="REFRESH"){ghostBuster.forceClearNow("manual");return}
        var item=currentSession(),id=uuid();if(!item)return
        if(label==="PIN"||label==="UNPIN")queueAction({id:id,kind:"pin",session_key:selectedSession,value:label==="PIN"},label==="PIN"?"Pinning":"Unpinning",{kind:"pin",value:label!=="PIN"})
        else if(label==="RENAME")openEditor("rename",selectedTitle)
        else if(label==="ARCHIVE"||label==="RESTORE ARCHIVE")queueAction({id:id,kind:"archive",session_key:selectedSession,value:label==="ARCHIVE"},label==="ARCHIVE"?"Archiving":"Restoring",{kind:"archive",value:label!=="ARCHIVE"})
        else if(label==="REMOVE")queueAction({id:id,kind:"hide",session_key:selectedSession,value:true},"Removing from Inbox",{kind:"restore",value:true})
        else if(label==="RESTORE")queueAction({id:id,kind:"restore",session_key:selectedSession,value:true},"Restoring",{kind:"hide",value:true})
        else if(label==="STOP")queueAction({id:id,kind:"abort",session_key:selectedSession},"Stopping",null)
        else if(label==="RETRY"){
            var failed=lastUserMessage("failed");if(failed)queueAction({id:id,kind:"retry",session_key:selectedSession,message_id:failed.id,text:failed.body},"Retrying",null)
        } else if(label==="REGENERATE"){
            var latest=lastUserMessage("complete");if(latest)queueAction({id:id,kind:"regenerate",session_key:selectedSession,text:latest.body},"Regenerating",null)
        }
    }
    function undoLast() {
        if(!undoAction||pendingActionId.length)return
        var value={id:uuid(),kind:undoAction.kind,session_key:selectedSession,value:undoAction.value}
        undoAction=null;queueAction(value,"Undoing",null)
    }
    function updatePending() {
        var copy=Object.assign({},pending), draftCopy=Object.assign({},drafts), dirty=false
        for(var i=0;i<actions.length;i++) {
            var row=actions[i],p=copy[row.id];if(!p)continue
            if(!p.accepted&&["queued","processing","completed"].indexOf(row.status)>=0) {
                p=Object.assign({},p,{accepted:true});copy[row.id]=p
                var d=draftCopy[p.session_key]
                if(p.kind==="send"&&d&&d.revision===p.draftRevision) {
                    draftCopy[p.session_key]={text:"",cursor:0,revision:++draftClock}
                    endpoint.sendMessage(4,JSON.stringify({session_key:p.session_key,draft:draftCopy[p.session_key]}))
                    dirty=true
                }
            }
            if(p.session_key===selectedSession||!conversationOpen) {
                if(row.status==="queued")resultText=p.label+" · queued"
                else if(row.status==="processing")resultText=p.label+" · working"
                else if(row.status==="completed"){resultText=completionLabel(p.kind);resultError=false}
                else if(row.status==="failed"){resultText=row.detail||"Action failed";resultError=true}
            }
            if(row.status==="completed"||row.status==="failed")delete copy[row.id]
        }
        pending=copy
        if(dirty){drafts=draftCopy;if(inputMode==="message")restoreDraft()}
    }
    function applySnapshot(text) {
        try {
            var snapshot=JSON.parse(text),anchor=followLatest?null:readingAnchor()
            agents=snapshot.agents||[];sessions=snapshot.sessions||[];actions=snapshot.actions||[]
            var changed=false
            if(snapshot.selected_session_key===selectedSession) {
                var nextMessages=visibleMessages(snapshot.messages||[]),nextRevision=revisionFor(nextMessages)
                changed=nextRevision!==messageRevision
                if(changed){messages=nextMessages;messageRevision=nextRevision}
            }
            var item=currentSession();if(item){selectedTitle=item.title;selectedAgent=item.agent_id}
            statusText=snapshot.bridge&&snapshot.bridge.last_error?"Bridge issue":"Online"
            updatePending()
            if(conversationOpen&&changed) {
                idleRefresh.restart()
                if(followLatest)settleScroll()
                else {
                    messageList.forceLayout()
                    if(anchor){
                        var index=messages.findIndex(function(row){return row.id===anchor.id})
                        if(index<0)index=Math.min(anchor.index,messages.length-1)
                        if(index>=0){
                            messageList.positionViewAtIndex(index,ListView.Beginning)
                            var delegate=messageList.itemAtIndex(index)
                            if(delegate)messageList.contentY=delegate.y-anchor.offset
                        }
                    }
                    newReply=true
                }
            }
        }catch(e){statusText="Invalid relay response"}
    }
    function applyStatus(contents) {
        if(contents==="CONNECTED"){
            statusText="Online"
            if(resultError&&resultText==="Chat relay unavailable; cached conversation retained."){
                resultText="";resultError=false;undoAction=null
            }
        } else statusText=contents
    }
    function appendEditor(value){composer.insert(value)}
    function backspaceEditor(){composer.key("backspace",false,false,false)}

    Timer{id:draftTimer;interval:300;onTriggered:root.flushDraft()}
    Timer{id:idleRefresh;interval:1800;onTriggered:if(!keyboardVisible)ghostBuster.forceClearNow("chat changed")}
    Component.onCompleted:endpoint.sendMessage(3,"drafts")
    Component.onDestruction:flushDraft()

    AppLoad {
        id:endpoint;applicationID:root.diagnosticMode?"chat-diagnostic":"chat"
        onMessageReceived:(type,contents)=>{
            if(type===104)root.applyDrafts(contents)
            else if(type===105){var remaining=Object.assign({},root.pending);delete remaining[contents];root.pending=remaining}
            else if(type===101)root.applySnapshot(contents)
            else if(type===102)root.applyStatus(contents)
            else if(type===103){root.statusText=contents;root.resultText=contents;root.resultError=true}
        }
    }

    Rectangle {
        id:navigationBar;anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;height:68*unit;color:"#ffffff";border.color:line;border.width:1
        Rectangle {
            visible:conversationOpen;anchors.left:parent.left;anchors.leftMargin:18*unit;anchors.verticalCenter:parent.verticalCenter;width:110*unit;height:44*unit;color:backTap.pressed?ink:"#fff";border.color:ink;border.width:2*unit
            Text{anchors.centerIn:parent;text:"BACK";color:parent.color===ink?"#fff":ink;font.family:"Noto Mono";font.pixelSize:14*unit;font.bold:true}
            MouseArea{id:backTap;anchors.fill:parent;onClicked:root.returnToConversationList()}
        }
        Text{anchors.left:parent.left;anchors.leftMargin:conversationOpen?150*unit:28*unit;anchors.verticalCenter:parent.verticalCenter;width:parent.width-520*unit;text:conversationOpen?selectedTitle:"Chats";elide:Text.ElideRight;color:ink;font.family:"Noto Serif";font.pixelSize:30*unit;font.weight:Font.DemiBold}
        Text{anchors.right:exitButton.left;anchors.rightMargin:24*unit;anchors.verticalCenter:parent.verticalCenter;text:(currentSession()&&currentSession().run_status==="working")?"WORKING":statusText.toUpperCase();color:(statusText==="Online"&&(!currentSession()||currentSession().run_status!=="working"))?muted:accent;font.family:"Noto Mono";font.pixelSize:14*unit;font.bold:true}
        Rectangle{id:exitButton;anchors.right:parent.right;anchors.rightMargin:18*unit;anchors.verticalCenter:parent.verticalCenter;width:92*unit;height:44*unit;color:exitTap.pressed?"#fff":ink;border.color:ink;border.width:2*unit;Text{anchors.centerIn:parent;text:"EXIT";color:parent.color===ink?"#fff":ink;font.family:"Noto Mono";font.pixelSize:14*unit;font.bold:true}MouseArea{id:exitTap;anchors.fill:parent;onClicked:{root.flushDraft();endpoint.terminate()}}}
    }

    Rectangle {
        id:actionBar;anchors.left:parent.left;anchors.right:parent.right;anchors.top:navigationBar.bottom;height:72*unit;color:"#ffffff";border.color:line;border.width:1
        Row {
            anchors.centerIn:parent;spacing:10*unit
            Repeater {
                model:conversationOpen?(moreActions?root.contextualActions().concat(["MORE"]):(currentSession()&&currentSession().run_status==="working"?["WRITE","STOP","MORE","REFRESH"]:["WRITE","MORE","REFRESH"])):["RECENT","ARCHIVED","REMOVED","SEARCH","NEW"]
                Rectangle {
                    required property string modelData
                    width:Math.max(145*unit,Math.min(235*unit,(actionBar.width-80*unit)/Math.max(5,parent.children.length)-10*unit));height:50*unit
                    color:buttonTap.pressed||(!conversationOpen&&((modelData==="RECENT"&&listMode==="inbox")||modelData.toLowerCase()===listMode))?ink:"#fff";border.color:ink;border.width:2*unit
                    opacity:1
                    Text{anchors.centerIn:parent;text:modelData;color:parent.color===ink?"#fff":ink;font.family:"Noto Mono";font.pixelSize:14*unit;font.bold:true}
                    MouseArea {
                        id:buttonTap;anchors.fill:parent
                        onClicked:{
                            if(conversationOpen)root.activateConversationAction(modelData)
                            else if(modelData==="SEARCH")root.openEditor("search",searchText)
                            else if(modelData==="NEW")root.openEditor("new","")
                            else{listMode=modelData==="RECENT"?"inbox":modelData.toLowerCase();searchText="";ghostBuster.forceClearNow("chat list")}
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        id:resultStrip;visible:resultText.length>0;anchors.left:parent.left;anchors.right:parent.right;anchors.top:actionBar.bottom;height:62*unit;color:resultError?"#f5ddd7":"#f1f1ec";border.color:resultError?accent:line;border.width:1
        Text{anchors.left:parent.left;anchors.leftMargin:26*unit;anchors.right:resultButtons.left;anchors.rightMargin:12*unit;anchors.verticalCenter:parent.verticalCenter;text:resultText;color:resultError?accent:ink;elide:Text.ElideRight;font.family:"Noto Sans";font.pixelSize:18*unit}
        Row{id:resultButtons;anchors.right:parent.right;anchors.rightMargin:18*unit;anchors.verticalCenter:parent.verticalCenter;spacing:12*unit
            Text{visible:undoAction!==null&&!pendingActionId.length;text:"UNDO";color:ink;font.family:"Noto Mono";font.pixelSize:15*unit;font.bold:true;MouseArea{anchors.fill:parent;anchors.margins:-12*unit;onClicked:root.undoLast()}}
            Text{text:"DISMISS";color:ink;font.family:"Noto Mono";font.pixelSize:15*unit;font.bold:true;MouseArea{anchors.fill:parent;anchors.margins:-12*unit;onClicked:{resultText="";resultError=false;undoAction=null}}}
        }
    }

    ListView {
        id:sessionList;visible:!conversationOpen
        anchors.top:resultStrip.visible?resultStrip.bottom:actionBar.bottom;anchors.bottom:keyboardVisible?editorPanel.top:parent.bottom;anchors.left:parent.left;anchors.right:parent.right;clip:true
        model:root.filteredSessions();spacing:0
        delegate:Rectangle {
            required property var modelData;width:sessionList.width;height:142*unit;color:"#fff";border.color:line;border.width:1
            Text{anchors.left:parent.left;anchors.leftMargin:34*unit;anchors.top:parent.top;anchors.topMargin:14*unit;width:parent.width-340*unit;text:(modelData.pinned?"●  ":"")+modelData.title;elide:Text.ElideRight;color:ink;font.family:"Noto Serif";font.pixelSize:25*unit;font.weight:modelData.unread?Font.Bold:Font.DemiBold}
            Text{anchors.left:parent.left;anchors.leftMargin:34*unit;anchors.top:parent.top;anchors.topMargin:54*unit;width:parent.width-340*unit;text:modelData.preview||"No messages yet";elide:Text.ElideRight;color:modelData.preview?ink:muted;font.family:"Noto Sans";font.pixelSize:18*unit}
            Text{anchors.left:parent.left;anchors.leftMargin:34*unit;anchors.bottom:parent.bottom;anchors.bottomMargin:14*unit;text:root.sessionMeta(modelData);color:modelData.run_status==="working"?accent:muted;font.family:"Noto Mono";font.pixelSize:14*unit}
            Rectangle{visible:listMode!=="inbox";anchors.right:parent.right;anchors.rightMargin:24*unit;anchors.verticalCenter:parent.verticalCenter;width:150*unit;height:50*unit;color:restoreTap.pressed?ink:"#fff";border.color:ink;border.width:2*unit;Text{anchors.centerIn:parent;text:"RESTORE";color:parent.color===ink?"#fff":ink;font.family:"Noto Mono";font.pixelSize:14*unit;font.bold:true}MouseArea{id:restoreTap;anchors.fill:parent;onClicked:{if(listMode==="removed")root.queueAction({id:root.uuid(),kind:"restore",session_key:modelData.session_key,value:true},"Restoring",null);else root.queueAction({id:root.uuid(),kind:"archive",session_key:modelData.session_key,value:false},"Restoring",null)}}}
            Text{visible:listMode==="inbox";anchors.right:parent.right;anchors.rightMargin:28*unit;anchors.verticalCenter:parent.verticalCenter;text:"›";color:ink;font.pixelSize:42*unit}
            MouseArea{anchors.left:parent.left;anchors.right:listMode==="inbox"?parent.right:parent.right;anchors.rightMargin:listMode==="inbox"?0:200*unit;anchors.top:parent.top;anchors.bottom:parent.bottom;onClicked:root.selectSession(modelData)}
        }
        Text{anchors.centerIn:parent;visible:sessionList.count===0;text:listMode==="removed"?"No removed chats":listMode==="archived"?"No archived chats":"No chats yet";color:muted;font.family:"Noto Serif";font.pixelSize:27*unit}
    }

    ListView {
        id:messageList;objectName:"messageList";visible:conversationOpen
        onHeightChanged:root.settleScroll()
        onWidthChanged:root.settleScroll()
        onContentHeightChanged:root.settleScroll()
        onMovementStarted:root.followLatest=false
        onMovementEnded:{root.followLatest=atYEnd;if(atYEnd)root.newReply=false}
        onContentYChanged:if(moving)root.followLatest=false
        anchors.top:resultStrip.visible?resultStrip.bottom:actionBar.bottom;anchors.bottom:editorPanel.top;anchors.left:parent.left;anchors.right:parent.right;anchors.margins:24*unit;clip:true;spacing:18*unit
        model:messages
        delegate:Item {
            required property var modelData;width:messageList.width;height:bubble.height
            Rectangle{id:bubble;width:Math.min(parent.width*0.78,Math.max(150*unit,messageText.implicitWidth+40*unit));height:Math.max(74*unit,messageText.implicitHeight+40*unit+(modelData.status!=="complete"?18*unit:0));anchors.right:modelData.role==="user"?parent.right:undefined;anchors.left:modelData.role==="user"?undefined:parent.left;color:modelData.role==="user"?"#f1eee4":"#fff";border.color:modelData.status==="failed"?accent:line;border.width:1;radius:8*unit
                Text{id:messageText;anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;anchors.margins:20*unit;text:modelData.body;textFormat:Text.MarkdownText;wrapMode:Text.Wrap;color:ink;font.family:"Noto Sans";font.pixelSize:22*unit}
                Text{anchors.right:parent.right;anchors.bottom:parent.bottom;anchors.margins:8*unit;visible:modelData.status!=="complete";text:modelData.status.toUpperCase();color:accent;font.family:"Noto Mono";font.pixelSize:11*unit}
            }
        }
    }

    Rectangle {
        objectName:"scrollToBottom"
        visible:conversationOpen&&!messageList.atYEnd&&messageList.count>0
        anchors.right:messageList.right;anchors.rightMargin:12*unit
        anchors.bottom:messageList.bottom;anchors.bottomMargin:12*unit
        width:164*unit;height:60*unit;color:ink;radius:6*unit
        Text {anchors.centerIn:parent;text:"LATEST";color:"white";font.pixelSize:18*unit;font.bold:true}
        MouseArea {anchors.fill:parent;onClicked:root.scrollToBottom()}
    }
    Rectangle {
        id:editorPanel;visible:conversationOpen||keyboardVisible
        anchors.left:parent.left;anchors.right:parent.right
        anchors.bottom:keyboardVisible?chatKeyboard.top:parent.bottom
        height:(keyboardVisible?(inputMode==="new"?250:190):100)*unit
        color:"#fff";border.color:line
        Text {
            anchors.left:parent.left;anchors.leftMargin:24*unit;anchors.top:parent.top;anchors.topMargin:12*unit
            text:inputMode==="message"?"MESSAGE · CTRL+ENTER TO SEND":inputMode.toUpperCase()
            color:muted;font.family:"Noto Mono";font.pixelSize:13*unit;font.bold:true
        }
        Row {
            id:agentPicker;visible:inputMode==="new";anchors.left:parent.left;anchors.leftMargin:24*unit
            anchors.top:parent.top;anchors.topMargin:40*unit;spacing:10*unit
            Repeater {
                model:root.agents
                Rectangle {
                    required property var modelData
                    width:Math.min(230,Math.max(140,agentLabel.implicitWidth+28))*unit;height:48*unit
                    color:selectedAgent===modelData.id?ink:"#fff";border.color:ink
                    Text{id:agentLabel;anchors.centerIn:parent;text:modelData.name||modelData.id;color:parent.color===ink?"white":ink;font.pixelSize:18*unit}
                    MouseArea{anchors.fill:parent;onClicked:root.selectedAgent=modelData.id}
                }
            }
        }
        TextComposer {
            id:composer;objectName:"composer"
            anchors.left:parent.left;anchors.leftMargin:24*unit;anchors.right:parent.right
            anchors.rightMargin:keyboardVisible?24*unit:200*unit
            anchors.top:parent.top;anchors.topMargin:(inputMode==="new"?100:40)*unit
            anchors.bottom:parent.bottom;anchors.bottomMargin:14*unit
            pixelSize:24*unit;ink:root.ink
            placeholder:inputMode==="message"?"Write a message…":"Type here…"
            onEdited:root.rememberDraft()
            onCursorPositionChanged:root.rememberDraft()
            onSubmitted:root.submitInput()
            onDismissed:{root.flushDraft();keyboardVisible=false}
        }
        Rectangle {
            visible:!keyboardVisible;anchors.right:parent.right;anchors.rightMargin:24*unit
            anchors.verticalCenter:parent.verticalCenter;width:150*unit;height:56*unit;color:ink
            Text{anchors.centerIn:parent;text:"WRITE";color:"white";font.pixelSize:18*unit}
            MouseArea{anchors.fill:parent;onClicked:root.openEditor("message",draftText)}
        }
    }
    OnScreenKeyboard {
        id:chatKeyboard;visible:keyboardVisible
        anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
        height:500*unit;terminalMode:false;unitScale:root.unit
        ink:root.ink;paper:"#fff";rule:root.line;soft:root.soft
        submitLabel:inputMode==="message"?"SEND":inputMode==="new"?"CREATE":inputMode.toUpperCase()
        submitEnabled:inputMode==="search"||(!pendingActionId.length&&(inputMode!=="new"||selectedAgent.length>0))
        onTextRequested:function(value){composer.insert(value)}
        onKeyRequested:function(value,ctrl,alt,shift){composer.key(value,ctrl,alt,shift)}
        onEditingRequested:function(action){composer.edit(action)}
        onSubmitRequested:root.submitInput()
        onCancelRequested:{root.flushDraft();keyboardVisible=false;inputMode="message";root.restoreDraft()}
    }
    Timer{interval:350;running:true;repeat:false;onTriggered:ghostBuster.forceClearNow("chat initial")}
}
