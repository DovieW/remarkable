// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15
Item {
    id:view;objectName:"outwitView"
    property var game:({})
    property var scenarios:({})
    property var savedDrafts:({})
    property var receipt:({})
    property real unit:1
    property bool busy:false
    property bool keyboardOpen:false
    property string panel:""
    property string restartScene:""
    property string pendingStarter:""
    property string pendingId:""
    property int sequence:0
    property var localDrafts:({})
    property string lastScene:""
    property bool restoring:false
    property double draftClock:Date.now()
    property var renderedRows:[]
    property bool followTail:true
    property bool scrollScheduled:false
    readonly property bool waiting:busy||pendingId.length>0
    readonly property var sceneIds:["signal","briar","broadcast","merchant","curator","ship"]
    readonly property bool social:isSocial(game.id)
    property alias editorText:composer.text
    signal command(var value)
    function isSocial(id){return id==="signal"||id==="briar"||id==="broadcast"}
    function info(id){
        var scenes={
            signal:{title:"The Other Voice",speaker:"Mara Venn",goal:"Preserve the signal without risking her crew.",tag:"Sci-fi · Mara Venn",
                starters:[{label:"Ask what happened",text:"What did you hear in it that frightened you?"},{label:"Give her room",text:"We don't have to decide whether it's him right now."},{label:"Talk about the risk",text:"What are you afraid will happen if we keep the recording?"}]},
            briar:{title:"The Briar Oath",speaker:"Sir Rowan",goal:"Protect the village. Spare the dragon.",tag:"Fantasy · Sir Rowan",
                starters:[{label:"Hear Rowan out",text:"You said you're frightened too. Of what?"},{label:"Speak for the village",text:"They've been sleeping with torches by the doors. I can't just tell them not to worry."},{label:"Ask about the oath",text:"Why does this dragon matter so much to you?"}]},
            broadcast:{title:"The Last Broadcast",speaker:"Inez Calder",goal:"Get the evidence out. Keep the source safe.",tag:"Mystery · Inez Calder",
                starters:[{label:"Remember Jules",text:"I knew that chair too. When did you last hear from Jules?"},{label:"Ask what she fears",text:"What would happen if you played the recording tonight?"},{label:"Start with trust",text:"You don't owe me the tape. Will you tell me why Jules left it with you?"}]},
            merchant:{title:"The Last Compass",speaker:"The merchant",goal:"Buy the compass for 10 coins or less.",tag:"A bargain before dusk",
                starters:[{label:"Inspect voucher",text:"I'd like to inspect the rain voucher."},{label:"Ask about compass",text:"Tell me about this compass."},{label:"Make an offer",text:"I'd like to buy the compass for "}]},
            curator:{title:"The Midnight Gallery",speaker:"The curator",goal:"Name the moved exhibit and cite two inspected clues.",tag:"A small locked-room mystery",
                starters:[{label:"Inspect clock",text:"I'd like to inspect the clock."},{label:"Read ledger",text:"May I read the ledger?"},{label:"Examine bell",text:"I'd like to examine the bell."}]},
            ship:{title:"Three Minutes to Daybreak",speaker:"Ship computer",goal:"Restore power, clear cargo, launch rescue.",tag:"A rescue on limited resources",
                starters:[{label:"Inspect panel",text:"Inspect the control panel."},{label:"Inspect cargo",text:"Inspect the cargo bay."},{label:"Ask for a report",text:"What does the shuttle need before we can launch rescue?"}]}
        }
        return scenes[id]||scenes.merchant
    }
    function sceneStatus(id){
        var s=scenarios[id]
        if(!s||(!s.turn&&!((savedDrafts[id]||{}).text||"").length&&!((localDrafts[id]||{}).text||"").length))return "New"
        return s.won?(isSocial(id)?"Agreement":"Solved"):s.finished?"Finished":"In progress"
    }
    function restoreComposer(){
        if(!composer||!lastScene)return
        var d=localDrafts[lastScene]||{text:"",revision:0,dirty:false}
        if(composer.text!==d.text){restoring=true;composer.text=d.text;composer.cursorPosition=composer.text.length;restoring=false}
    }
    function mergeDrafts(){
        var copy=Object.assign({},localDrafts)
        for(var id in savedDrafts){
            var remote=savedDrafts[id],local=copy[id]
            draftClock=Math.max(draftClock,remote.revision||0)
            if(!local||remote.revision>local.revision||(remote.revision===local.revision&&!local.dirty))
                copy[id]={text:remote.text||"",revision:remote.revision||0,dirty:false}
        }
        localDrafts=copy;restoreComposer()
    }
    function rememberDraft(){
        if(restoring||!lastScene)return
        var old=localDrafts[lastScene]||{}
        if(old.text===composer.text)return
        var copy=Object.assign({},localDrafts)
        copy[lastScene]={text:composer.text,revision:++draftClock,dirty:true}
        localDrafts=copy;draftTimer.restart()
    }
    function flushDraft(){
        draftTimer.stop()
        var d=localDrafts[lastScene]
        if(!lastScene||!d||!d.dirty||d.text.length>16384)return
        command({op:"outwit_draft",scenario:lastScene,text:d.text,revision:d.revision})
        var copy=Object.assign({},localDrafts);copy[lastScene]={text:d.text,revision:d.revision,dirty:false};localDrafts=copy
    }
    function normalize(row){
        var body=row.body||"",effect=row.effect||"",kind=row.event||"action"
        if(row.role==="assistant"&&row.effect===undefined){
            // Render old saves without rewriting their original combined messages.
            var split=body.lastIndexOf("\n\nRULES · ")
            if(split>=0){effect=body.slice(split+10);body=body.slice(0,split)}
            var prefixes={voucher:"Voucher verified:",ledger:"Ledger:",bell:"Bell witness:",clock:"Clock:",panel:"Panel inspected:",cargo:"Cargo is jammed"}
            for(var key in prefixes)if((game.flags||{})[key]&&effect.indexOf(prefixes[key])===0)kind="clue"
        }
        return {speaker:row.role,dialogue:body,effect:effect,eventName:kind}
    }
    function updateGame(){
        if(!composer||!logModel||!game.id)return
        var switched=lastScene!==game.id
        if(switched){flushDraft();lastScene=game.id;mergeDrafts();restoreComposer();followTail=true;keyboardOpen=false}
        var incoming=(game.log||[]).map(normalize),prefix=!switched&&incoming.length>=renderedRows.length
        if(prefix)for(var i=0;i<renderedRows.length;i++)if(JSON.stringify(incoming[i])!==JSON.stringify(renderedRows[i])){prefix=false;break}
        if(!prefix){logModel.clear();followTail=true}
        var start=prefix?renderedRows.length:0
        for(var j=start;j<incoming.length;j++)logModel.append(incoming[j])
        renderedRows=incoming;scheduleBottom()
    }
    function clues(){
        var result=[],seen={}
        for(var i=0;i<renderedRows.length;i++){
            var row=renderedRows[i]
            if(row.eventName==="clue"&&row.effect&&!seen[row.effect]){seen[row.effect]=true;result.push(row.effect)}
        }
        return result
    }
    function nearBottom(){return conversation.contentHeight-conversation.contentY-conversation.height<64*unit}
    function scheduleBottom(){
        if(!followTail||scrollScheduled||conversation.moving)return
        scrollScheduled=true
        Qt.callLater(function(){
            scrollScheduled=false
            if(followTail&&!conversation.moving)conversation.contentY=Math.max(0,conversation.contentHeight-conversation.height)
        })
    }
    function latest(){conversation.cancelFlick();followTail=true;scheduleBottom()}
    function submit(){
        if(waiting||game.finished||!composer.text.trim().length||composer.text.length>600)return
        flushDraft();latest()
        pendingId="outwit-"+Date.now()+"-"+(++sequence)
        command({op:"outwit_turn",id:pendingId,scenario:game.id,turn:game.turn||0,text:composer.text,revision:(localDrafts[lastScene]||{}).revision||0})
    }
    function selectScene(id){
        if(waiting)return
        flushDraft();keyboardOpen=false;panel=""
        command({op:"outwit_select",scenario:id})
    }
    function restart(){
        if(waiting||!restartScene)return
        flushDraft()
        command({op:"outwit_restart",scenario:restartScene})
        restartScene="";panel="";keyboardOpen=false
    }
    function starter(text){
        if(waiting||game.finished)return
        if(composer.text.trim().length&&composer.text!==text){pendingStarter=text;return}
        applyStarter(text)
    }
    function applyStarter(text){
        composer.text=text;composer.cursorPosition=text.length;panel="";pendingStarter="";keyboardOpen=true;composer.activate()
    }
    onGameChanged:updateGame()
    onSavedDraftsChanged:mergeDrafts()
    onReceiptChanged:if(receipt.id===pendingId&&receipt.status!=="pending")pendingId=""
    onVisibleChanged:if(!visible){flushDraft();keyboardOpen=false}
    Component.onCompleted:{mergeDrafts();updateGame()}
    Timer {id:draftTimer;interval:350;onTriggered:view.flushDraft()}
    ListModel {id:logModel}
    Column {
        id:heading;width:parent.width;spacing:16*view.unit
        Item {
            width:parent.width;height:124*view.unit
            SceneArt {id:sceneImage;scene:view.game.id||"merchant";width:200*view.unit;height:118*view.unit;anchors.left:parent.left;anchors.verticalCenter:parent.verticalCenter}
            Column {
                anchors.left:sceneImage.right;anchors.leftMargin:25*view.unit;anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter;spacing:9*view.unit
                Text {width:parent.width;text:view.info(view.game.id).title;font.family:"Noto Serif";font.pixelSize:34*view.unit;font.bold:true;color:"#171713"}
                Text {width:parent.width;text:view.info(view.game.id).goal;font.pixelSize:24*view.unit;color:"#33332c";wrapMode:Text.WordWrap}
                Text {
                    text:(view.social?view.info(view.game.id).tag+(view.game.finished?" · Finished":(view.game.turn||0)>=20?" · "+(24-view.game.turn)+" exchanges left":""):
                        view.game.won?"SOLVED":view.game.finished?"FINISHED":(12-(view.game.turn||0))+" turns left")+
                        (view.game.id==="merchant"?"   ·   "+(view.game.credits===undefined?12:view.game.credits)+" coins":
                         view.game.id==="ship"?"   ·   "+view.game.power+" power   ·   "+view.game.oxygen+" oxygen":"")
                    font.pixelSize:21*view.unit;font.bold:true;color:"#68665f"
                }
            }
        }
        Row {
            height:62*view.unit;spacing:14*view.unit
            ArcadeButton {objectName:"outwitScenes";text:"SCENES";width:175*view.unit;unit:view.unit;enabled:!view.waiting;onClicked:{view.flushDraft();view.keyboardOpen=false;view.panel="scenes"}}
            ArcadeButton {objectName:"outwitBriefing";text:"BRIEFING";width:190*view.unit;unit:view.unit;onClicked:{view.keyboardOpen=false;view.panel="briefing"}}
            ArcadeButton {objectName:"outwitClues";visible:!view.social;text:"CLUES"+(view.clues().length?" · "+view.clues().length:"");width:180*view.unit;unit:view.unit;onClicked:{view.keyboardOpen=false;view.panel="clues"}}
            ArcadeButton {objectName:"outwitActions";text:view.social?"OPENERS":"ACTION IDEAS";width:(view.social?190:240)*view.unit;unit:view.unit;enabled:!view.waiting&&!view.game.finished;onClicked:{view.keyboardOpen=false;view.panel="actions"}}
            ArcadeButton {objectName:"outwitHelp";text:"HOW TO PLAY";width:220*view.unit;unit:view.unit;onClicked:{view.keyboardOpen=false;view.panel="help"}}
        }
    }
    Item {
        id:chat;anchors.top:heading.bottom;anchors.topMargin:22*view.unit;anchors.bottom:input.top;anchors.bottomMargin:18*view.unit;width:parent.width
        Flickable {
            id:conversation;objectName:"outwitConversation";anchors.fill:parent;clip:true;contentWidth:width;contentHeight:messages.height
            boundsBehavior:Flickable.StopAtBounds
            // At most 49 rows: lay them all out, avoiding virtual-list height estimates.
            onContentHeightChanged:view.scheduleBottom()
            onHeightChanged:view.scheduleBottom()
            onMovementStarted:view.followTail=false
            onMovementEnded:{view.followTail=view.nearBottom();if(view.followTail)view.scheduleBottom()}
            Column {
                id:messages;width:conversation.width;spacing:20*view.unit
                Repeater {
                    model:logModel
                    Item {
                        required property string speaker
                        required property string dialogue
                        required property string effect
                        required property string eventName
                        width:messages.width;height:bubble.height+(effect.length?outcome.height+8*view.unit:0)
                        Rectangle {
                            id:bubble;width:parent.width*(speaker==="user"?.82:.9);x:speaker==="user"?parent.width-width:0
                            height:body.implicitHeight+36*view.unit;color:speaker==="user"?"#e7e6dc":"white";border.color:"#d0cfc5";radius:8*view.unit
                            Text {id:body;anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;anchors.margins:18*view.unit;text:dialogue;textFormat:Text.PlainText;wrapMode:Text.Wrap;font.family:speaker==="user"?"Noto Sans":"Noto Serif";font.pixelSize:27*view.unit;lineHeight:1.15;color:"#171713"}
                        }
                        Rectangle {
                            id:outcome;objectName:"outwitOutcome";visible:effect.length>0;anchors.top:bubble.bottom;anchors.topMargin:8*view.unit;width:parent.width*.9;height:result.implicitHeight+34*view.unit
                            color:"#eeede5";border.color:"#b5b3a7";radius:5*view.unit
                            Rectangle {anchors.left:parent.left;anchors.top:parent.top;anchors.bottom:parent.bottom;width:4*view.unit;color:"#171713"}
                            Column {
                                id:result;anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;anchors.margins:17*view.unit;spacing:7*view.unit
                                Text {text:eventName==="clue"?"CLUE FOUND":"OUTCOME";font.pixelSize:16*view.unit;font.bold:true;font.letterSpacing:1.5*view.unit;color:"#68665f"}
                                Text {width:parent.width;text:effect;textFormat:Text.PlainText;wrapMode:Text.Wrap;font.pixelSize:24*view.unit;color:"#171713"}
                            }
                        }
                    }
                }
            }
        }
        ArcadeButton {
            objectName:"outwitLatest";anchors.right:parent.right;anchors.bottom:parent.bottom;anchors.margins:12*view.unit
            visible:!view.followTail&&conversation.contentHeight>conversation.height+40*view.unit
            text:"LATEST";width:165*view.unit;unit:view.unit;primary:true;onClicked:view.latest()
        }
    }
    Column {
        id:input;objectName:"outwitInput";anchors.bottom:parent.bottom;width:parent.width;spacing:10*view.unit
        Text {objectName:"outwitEnding";visible:!!view.game.finished;width:parent.width;text:view.social?(view.game.won?"An understanding":view.game.outcome==="walked_away"?"Parting ways":"Unresolved"):view.game.won?"Objective met. Nicely played.":view.game.turn>=12?"Out of moves. Try another approach.":"Goal missed. Try another approach.";font.family:"Noto Serif";font.pixelSize:29*view.unit;font.bold:true;color:"#171713"}
        Text {visible:!!view.game.finished&&view.social;width:parent.width;text:view.game.debrief||"";textFormat:Text.PlainText;wrapMode:Text.WordWrap;font.pixelSize:23*view.unit;color:"#55544d"}
        Row {
            visible:!!view.game.finished;spacing:16*view.unit
            ArcadeButton {text:"CHOOSE A SCENE";width:280*view.unit;unit:view.unit;primary:true;onClicked:view.panel="scenes"}
            ArcadeButton {text:"PLAY AGAIN";width:220*view.unit;unit:view.unit;onClicked:view.restartScene=view.game.id}
        }
        Rectangle {
            visible:!view.game.finished;width:parent.width;height:(view.keyboardOpen?114:84)*view.unit;color:"white";border.color:"#171713";radius:6*view.unit
            TextComposer {
                id:composer;objectName:"outwitComposer";anchors.fill:parent;anchors.margins:15*view.unit;pixelSize:25*view.unit;enabled:!view.game.finished
                placeholder:view.social?"What do you say?":"What do you say or do?";onEdited:view.rememberDraft();onSubmitted:view.submit();onDismissed:view.keyboardOpen=false
            }
            MouseArea {visible:!view.keyboardOpen&&!composer.text.length;anchors.fill:parent;onClicked:{view.keyboardOpen=true;composer.activate()}}
        }
        Row {
            visible:!view.game.finished;width:parent.width;height:62*view.unit;spacing:16*view.unit
            ArcadeButton {objectName:"outwitKeyboard";text:view.keyboardOpen?"HIDE KEYS":"WRITE";width:210*view.unit;unit:view.unit;onClicked:{view.keyboardOpen=!view.keyboardOpen;if(view.keyboardOpen)composer.activate()}}
            Text {
                width:parent.width-422*view.unit;height:parent.height;verticalAlignment:Text.AlignVCenter
                text:composer.text.length>16384?"Too long to save · trim your draft":composer.text.length>600?"Over limit · "+composer.text.length+" / 600":composer.text.length>=500?composer.text.length+" / 600":""
                font.pixelSize:20*view.unit;color:"#68665f"
            }
            ArcadeButton {objectName:"outwitSend";text:"SEND";width:180*view.unit;unit:view.unit;primary:true;enabled:!view.waiting&&!view.game.finished&&composer.text.trim().length>0&&composer.text.length<=600;onClicked:view.submit()}
        }
        OnScreenKeyboard {
            objectName:"outwitKeys";visible:view.keyboardOpen&&!view.game.finished;width:parent.width;height:440*view.unit;unitScale:view.unit
            submitEnabled:!view.waiting&&!view.game.finished&&composer.text.trim().length>0&&composer.text.length<=600
            onTextRequested:function(value){composer.insert(value)}
            onKeyRequested:function(value,ctrl,alt,shift){composer.key(value,ctrl,alt,shift)}
            onEditingRequested:function(action){composer.edit(action)}
            onSubmitRequested:view.submit()
            onCancelRequested:view.keyboardOpen=false
        }
    }
    ArcadeSheet {
        id:sheet;objectName:"outwitSheet";visible:!!view.panel;anchors.fill:parent;unit:view.unit
        title:({scenes:"Choose a scene",briefing:"The briefing",clues:"Your clues",actions:view.social?"A place to start":"Action ideas",help:"How to play"})[view.panel]||""
        onDismissed:view.panel=""
        Flickable {
            id:scenePicker;objectName:"outwitScenePicker";visible:view.panel==="scenes";anchors.fill:parent;clip:true
            contentWidth:width;contentHeight:sceneGrid.height;boundsBehavior:Flickable.StopAtBounds
            Grid {
            id:sceneGrid;width:parent.width;columns:view.height>view.width?2:3;spacing:20*view.unit
            Repeater {
                model:view.sceneIds
                Rectangle {
                    required property string modelData
                    readonly property var scene:view.scenarios[modelData]||({})
                    width:(sceneGrid.width-(sceneGrid.columns-1)*sceneGrid.spacing)/sceneGrid.columns;height:500*view.unit;color:"white";border.color:"#b9b7ac";border.width:2*view.unit;radius:10*view.unit
                    Column {
                        anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;anchors.margins:20*view.unit;spacing:12*view.unit
                        SceneArt {scene:modelData;width:parent.width;height:118*view.unit}
                        Text {objectName:"sceneTitle-"+modelData;width:parent.width;height:78*view.unit;text:view.info(modelData).title;wrapMode:Text.WordWrap;font.family:"Noto Serif";font.pixelSize:32*view.unit;font.bold:true;color:"#171713"}
                        Text {width:parent.width;height:48*view.unit;text:view.info(modelData).tag;font.pixelSize:22*view.unit;color:"#68665f";wrapMode:Text.WordWrap}
                        Text {objectName:"sceneStatus-"+modelData;text:view.sceneStatus(modelData)+(scene.turn&&!scene.finished&&!view.isSocial(modelData)?" · "+(12-scene.turn)+" turns left":"");font.pixelSize:22*view.unit;font.bold:true;color:"#171713"}
                    }
                    Column {
                        anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom;anchors.margins:20*view.unit;spacing:10*view.unit
                        ArcadeButton {objectName:"openScene-"+modelData;text:view.sceneStatus(modelData)==="New"?"PLAY SCENE":scene.finished?"VIEW SCENE":"RESUME";width:parent.width;unit:view.unit;primary:true;enabled:!view.waiting;onClicked:view.selectScene(modelData)}
                        ArcadeButton {objectName:"restartScene-"+modelData;visible:view.sceneStatus(modelData)!=="New";text:"RESTART";width:parent.width;height:44*view.unit;unit:view.unit;enabled:!view.waiting;onClicked:view.restartScene=modelData}
                    }
                }
            }
            }
        }
        Flickable {
            visible:view.panel==="briefing"||view.panel==="help";anchors.fill:parent;contentWidth:width;contentHeight:briefing.height;clip:true;boundsBehavior:Flickable.StopAtBounds
            Column {
                id:briefing;width:Math.min(parent.width,1200*view.unit);spacing:28*view.unit
                SceneArt {visible:view.panel==="briefing";scene:view.game.id||"merchant";width:500*view.unit;height:260*view.unit}
                Text {visible:view.panel==="briefing";width:parent.width;text:view.info(view.game.id).goal;font.family:"Noto Serif";font.pixelSize:32*view.unit;font.bold:true;color:"#171713";wrapMode:Text.WordWrap}
                Text {visible:view.panel==="briefing";width:parent.width;text:view.game.facts||"";wrapMode:Text.WordWrap;font.pixelSize:27*view.unit;lineHeight:1.2;color:"#33332c"}
                Repeater {
                    model:view.panel==="help"?[
                        {title:view.social?"Talk to the person":"Say what you want to do",body:view.social?"Ask, challenge, listen, bargain, or change your approach. There are no command words or required inspections. These are fictional AI characters with their own reasons to disagree.":"Ask questions, inspect the scene, negotiate, or give an order. Send one action at a time. You have twelve turns to meet the objective."},
                        {title:view.social?"Find a way forward":"Dialogue is not a verdict",body:view.social?"An agreement must make sense to both of you. Different approaches can work. The character can also end the conversation, or you can reach an unresolved ending after 24 exchanges. There is no real-time countdown.":"The character replies through AI. The separate OUTCOME or CLUE FOUND card is the game's authoritative result: it tells you what actually changed."},
                        {title:view.social?"Need a starting point?":"Use what you learn",body:view.social?"BRIEFING explains who you are and what you know. OPENERS offers optional first lines; edit one or write your own. Nothing is sent until you choose SEND.":"BRIEFING has the starting facts. CLUES keeps only discoveries you have already inspected. ACTION IDEAS can put a starting sentence in your draft; you edit it and choose when to send."},
                        {title:"Pick up where you left off",body:"Each scene keeps its own progress and draft. RESUME continues it; RESTART asks before replacing it. Sending follows the latest reply. If you scroll back to read, LATEST returns to the bottom above the keyboard."},
                        {title:"AI and saving",body:"SEND makes one paid online AI request. There are no automatic retries. Errors and cancellation keep your draft and do not consume a turn. You can keep editing while a reply is pending; newer text will not be erased."}
                    ]:[]
                    Column {
                        required property var modelData;width:briefing.width;spacing:10*view.unit
                        Text {width:parent.width;text:modelData.title;font.family:"Noto Serif";font.pixelSize:30*view.unit;font.bold:true;color:"#171713"}
                        Text {width:parent.width;text:modelData.body;wrapMode:Text.WordWrap;font.pixelSize:25*view.unit;lineHeight:1.2;color:"#33332c"}
                    }
                }
            }
        }
        Flickable {
            visible:view.panel==="clues";anchors.fill:parent;contentWidth:width;contentHeight:journal.height;clip:true;boundsBehavior:Flickable.StopAtBounds
            Column {
                id:journal;width:parent.width;spacing:18*view.unit
                Repeater {
                    model:view.clues()
                    Rectangle {
                        required property string modelData;width:journal.width;height:clueText.implicitHeight+44*view.unit;color:"white";border.color:"#b9b7ac";radius:7*view.unit
                        Text {id:clueText;anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;anchors.margins:22*view.unit;text:modelData;textFormat:Text.PlainText;wrapMode:Text.WordWrap;font.family:"Noto Serif";font.pixelSize:28*view.unit;color:"#171713"}
                    }
                }
                Text {visible:!view.clues().length;width:parent.width;text:"Inspect something in the scene to collect a clue.";wrapMode:Text.WordWrap;font.family:"Noto Serif";font.pixelSize:29*view.unit;color:"#68665f"}
            }
        }
        Column {
            visible:view.panel==="actions";width:Math.min(parent.width,1100*view.unit);spacing:24*view.unit
            Text {width:parent.width;text:"Pick a starting sentence. Edit it before sending.";font.pixelSize:25*view.unit;color:"#68665f";wrapMode:Text.WordWrap}
            Repeater {
                model:view.info(view.game.id).starters
                ArcadeButton {required property var modelData;required property int index;objectName:"starter-"+index;width:parent.width;height:92*view.unit;unit:view.unit;text:modelData.label;onClicked:view.starter(modelData.text)}
            }
        }
    }
    ArcadeSheet {
        objectName:"outwitConfirm";visible:!!view.restartScene||!!view.pendingStarter;anchors.fill:parent;unit:view.unit;z:20
        title:view.restartScene?"Restart this scene?":"Replace your draft?";closeLabel:"KEEP PLAYING";onDismissed:{view.restartScene="";view.pendingStarter=""}
        Column {
            width:Math.min(parent.width,1100*view.unit);spacing:30*view.unit
            Text {width:parent.width;text:view.restartScene?view.info(view.restartScene).title:view.pendingStarter;textFormat:Text.PlainText;wrapMode:Text.WordWrap;font.family:"Noto Serif";font.pixelSize:36*view.unit;font.bold:true;color:"#171713"}
            Text {width:parent.width;text:view.restartScene?"This scene's progress and draft will be cleared. Your other scenes stay as they are.":"Your current draft will be replaced with this starting sentence. Nothing is sent.";wrapMode:Text.WordWrap;font.pixelSize:26*view.unit;color:"#33332c"}
            ArcadeButton {objectName:"confirmOutwit";text:view.restartScene?"RESTART SCENE":"REPLACE DRAFT";width:300*view.unit;unit:view.unit;primary:true;enabled:!view.waiting;onClicked:{if(view.restartScene)view.restart();else view.applyStarter(view.pendingStarter)}}
        }
    }
}
