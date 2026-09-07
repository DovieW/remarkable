// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15
import net.asivery.AppLoad 1.0
import xofm.libs.ghostbuster 1.0

Rectangle {
    id:root;color:"#f6f5f0"
    property var state:({})
    property string page:"home"
    property string confirmAction:""
    property bool settingsOpen:false
    readonly property var catalog:[
        {id:"conquest",name:"Space Conquest"},{id:"alchemy",name:"Paper Alchemy"},{id:"outwit",name:"Outwit"},
        {id:"hollowkeep",name:"Hollowkeep"},{id:"ironbound",name:"Ironbound"},{id:"hearthlands",name:"Hearthlands"},
        {id:"solitaire",name:"Solitaire"},{id:"mahjong",name:"Mahjong Solitaire"},{id:"yahtzee",name:"Yahtzee"}
    ]
    function pageTitle(){for(var i=0;i<catalog.length;i++)if(catalog[i].id===page)return catalog[i].name.toUpperCase();return "PAPER ARCADE"}
    readonly property real unit:Math.max(0.6,Math.min(width/1872,height/1404))
    signal close
    function unloading(){outwit.flushDraft();endpoint.terminate()}
    function send(value){endpoint.sendMessage(1,JSON.stringify(value))}
    function refresh(){ghostBuster.forceClearNow("arcade page")}
    function quietConquestNotice(){
        var notice=root.state.notice||""
        return ["","Games save after every action. Conquest and known Alchemy recipes work offline.",
            "Fleet queued; ships launch on End Turn.","Order cancelled.","New game ready."].indexOf(notice)>=0||
            notice==="Turn "+(root.state.conquest||{}).turn+" · saved"
    }
    AppLoad {
        id:endpoint;objectName:"arcadeEndpoint";applicationID:"paper-arcade"
        onMessageReceived:function(type,contents){if(type===101){try{root.state=JSON.parse(contents)}catch(e){return}if(!root.state.quietUpdate)cleanup.restart();else cleanup.stop()}}
    }
    Timer {id:cleanup;interval:1200;onTriggered:root.refresh()}
    Component.onCompleted:endpoint.sendMessage(3,"snapshot")
    Rectangle {
        id:header;anchors.top:parent.top;width:parent.width;height:(root.page==="home"?116:90)*root.unit;color:root.page==="home"?"#f6f5f0":"white";border.color:root.page==="home"?"transparent":"#c9c8c1"
        Row {
            anchors.left:parent.left;anchors.leftMargin:(root.page==="home"?48:24)*root.unit;anchors.verticalCenter:parent.verticalCenter;spacing:24*root.unit
            ArcadeButton {visible:root.page!=="home";text:"ARCADE";width:140*root.unit;unit:root.unit;onClicked:{root.page="home";root.refresh()}}
            Text {text:root.pageTitle();font.family:"Noto Serif";font.pixelSize:(root.page==="home"?46:34)*root.unit;font.bold:true;anchors.verticalCenter:parent.verticalCenter;color:"#171713"}
        }
        Row {
            anchors.right:parent.right;anchors.rightMargin:(root.page==="home"?48:20)*root.unit;anchors.verticalCenter:parent.verticalCenter;spacing:12*root.unit
            ArcadeButton {objectName:"arcadeAiSettings";visible:root.page==="alchemy"||root.page==="outwit";text:"AI SETTINGS";width:170*root.unit;unit:root.unit;onClicked:root.settingsOpen=true}
            ArcadeButton {visible:root.page!=="home";text:"REFRESH";width:135*root.unit;unit:root.unit;onClicked:root.refresh()}
            ArcadeButton {text:"EXIT";width:100*root.unit;unit:root.unit;primary:true;onClicked:root.unloading()}
        }
    }
    Rectangle {
        id:status;anchors.top:header.bottom;width:parent.width
        objectName:"arcadeStatus"
        visible:!!root.state.busy||root.state.writable===false||root.state.noticeKind==="error"||
            (root.state.noticeKind===undefined&&root.page!=="home"&&!root.quietConquestNotice())
        height:visible?60*root.unit:0;color:"#e9e8e0"
        Text {anchors.left:parent.left;anchors.leftMargin:24*root.unit;anchors.right:cancel.left;anchors.rightMargin:20*root.unit;anchors.verticalCenter:parent.verticalCenter;text:root.state.notice||"Loading saved games…";font.family:"Noto Sans";font.pixelSize:20*root.unit;color:"#33332c";elide:Text.ElideRight}
        ArcadeButton {id:cancel;visible:!!root.state.busy;anchors.right:parent.right;anchors.rightMargin:20*root.unit;anchors.verticalCenter:parent.verticalCenter;text:"CANCEL AI";height:46*root.unit;unit:root.unit;onClicked:root.send({op:"cancel_ai"})}
    }
    Item {
        anchors.top:status.bottom;anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.right:parent.right;anchors.margins:30*root.unit
        ArcadeHome {
            visible:root.page==="home";anchors.fill:parent;catalog:root.catalog;unit:root.unit
            writable:root.state.writable!==false
            onChosen:function(gameId){root.page=gameId;root.refresh()}
        }
        ConquestView {anchors.fill:parent;visible:root.page==="conquest";game:root.state.conquest||({});unit:root.unit;enabled:!root.state.busy&&root.state.writable!==false;onCommand:function(value){root.send(value)}}
        AlchemyView {anchors.fill:parent;visible:root.page==="alchemy";game:root.state.alchemy||({});receipt:root.state.receipt||({});unit:root.unit;busy:!!root.state.busy;enabled:root.state.writable!==false;onCommand:function(value){root.send(value)}}
        OutwitView {id:outwit;anchors.fill:parent;visible:root.page==="outwit";game:root.state.outwit||({});scenarios:root.state.scenarios||({});savedDrafts:root.state.drafts||({});receipt:root.state.receipt||({});unit:root.unit;busy:!!root.state.busy;enabled:root.state.writable!==false;onCommand:function(value){root.send(value)}}
        Loader {anchors.fill:parent;active:["hollowkeep","ironbound","hearthlands","solitaire","mahjong","yahtzee"].indexOf(root.page)>=0;sourceComponent:root.page==="hollowkeep"?hollowComponent:root.page==="ironbound"?ironComponent:root.page==="hearthlands"?hearthComponent:root.page==="solitaire"?solitaireComponent:root.page==="mahjong"?mahjongComponent:yahtzeeComponent;enabled:root.state.writable!==false}
    }
    Component {id:hollowComponent;HollowkeepView {game:(root.state.gameData||{}).hollowkeep||({});receipt:root.state.receipt||({});unit:root.unit;busy:!!root.state.busy;onCommand:function(value){root.send(value)}}}
    Component {id:ironComponent;IronboundView {game:(root.state.gameData||{}).ironbound||({});receipt:root.state.receipt||({});unit:root.unit;busy:!!root.state.busy;onCommand:function(value){root.send(value)}}}
    Component {id:hearthComponent;HearthlandsView {game:(root.state.gameData||{}).hearthlands||({});receipt:root.state.receipt||({});unit:root.unit;busy:!!root.state.busy;onCommand:function(value){root.send(value)}}}
    Component {id:solitaireComponent;SolitaireView {game:(root.state.gameData||{}).solitaire||({});receipt:root.state.receipt||({});unit:root.unit;busy:!!root.state.busy;onCommand:function(value){root.send(value)}}}
    Component {id:mahjongComponent;MahjongView {game:(root.state.gameData||{}).mahjong||({});receipt:root.state.receipt||({});unit:root.unit;busy:!!root.state.busy;onCommand:function(value){root.send(value)}}}
    Component {id:yahtzeeComponent;YahtzeeView {game:(root.state.gameData||{}).yahtzee||({});receipt:root.state.receipt||({});unit:root.unit;busy:!!root.state.busy;onCommand:function(value){root.send(value)}}}
    Rectangle {
        visible:root.settingsOpen;anchors.fill:parent;color:"#eeeee9";z:20
        MouseArea {anchors.fill:parent}
        Column {
            anchors.centerIn:parent;width:1100*root.unit;spacing:32*root.unit
            Text {text:"ARCADE AI SETTINGS";font.family:"Noto Serif";font.pixelSize:42*root.unit;font.bold:true}
            Text {width:parent.width;wrapMode:Text.WordWrap;text:"Only this Arcade app changes. The existing Inkling key is read in the native backend; no handwriting, documents, Inkling history, or key material enters game prompts. AI calls can incur API charges.";font.pixelSize:26*root.unit}
            Row {
                spacing:18*root.unit
                Repeater {model:["gpt-5.6-luna","gpt-5.6-terra","gpt-5.6-sol"];ArcadeButton {required property string modelData;text:modelData;width:330*root.unit;unit:root.unit;primary:(root.state.settings||{}).model===modelData;enabled:!root.state.busy;onClicked:root.send({op:"settings",model:modelData,tier:(root.state.settings||{}).tier||"fast"})}}
            }
            Row {
                spacing:18*root.unit
                ArcadeButton {text:"NORMAL";width:250*root.unit;unit:root.unit;primary:(root.state.settings||{}).tier==="auto";enabled:!root.state.busy;onClicked:root.send({op:"settings",model:root.state.settings.model,tier:"auto"})}
                ArcadeButton {text:"FAST / PRIORITY";width:300*root.unit;unit:root.unit;primary:(root.state.settings||{}).tier==="fast";enabled:!root.state.busy;onClicked:root.send({op:"settings",model:root.state.settings.model,tier:"fast"})}
            }
            Text {width:parent.width;wrapMode:Text.WordWrap;text:"Paper Arcade is GPL-2.0-or-later, without warranty. Space Conquest adapts KDE Konquest v26.08.0. Full credits and license are included in the app bundle and source.";font.pixelSize:23*root.unit;color:"#68665f"}
            ArcadeButton {text:"BACK TO GAME";width:350*root.unit;unit:root.unit;primary:true;onClicked:{root.settingsOpen=false;root.refresh()}}
        }
    }
}
