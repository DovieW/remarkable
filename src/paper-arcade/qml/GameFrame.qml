// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15
Item {
    id:frame
    property var game:({})
    property var receipt:({})
    property real unit:1
    property bool busy:false
    property string gameId:""
    property string title:""
    property string summary:""
    property var guide:[]
    property bool pending:false
    property bool helpOpen:false
    property bool setupOpen:false
    property string setupDifficulty:"standard"
    property string setupStarter:"vanguard"
    property bool retry:false
    property string extraLabel:""
    property bool undoAvailable:false
    readonly property bool started:gameId==="hearthlands"?!!game.started:!!game.phase&&game.phase!=="idle"
    readonly property bool finished:gameId==="hearthlands"?!!game.finished:game.phase==="won"||game.phase==="lost"
    readonly property bool ready:!busy&&!pending
    default property alias contents:body.data
    property alias body:body
    signal command(var value)
    signal extra
    function submit(value){
        if(!ready)return
        value.revision=game.revision||0
        value.id=gameId+"-"+value.revision+"-"+value.op
        pending=true;command(value)
    }
    function setup(same){retry=same;setupDifficulty=game.difficulty||"standard";setupStarter=game.starter||"vanguard";setupOpen=true}
    function start(){
        var value={op:gameId+"_new",seed:retry?game.seed:1+Math.floor(Date.now()%4294967294)}
        if(gameId!=="hearthlands")value.difficulty=setupDifficulty
        if(gameId==="hollowkeep")value.starter=setupStarter
        setupOpen=false;submit(value)
    }
    onGameChanged:pending=false
    onReceiptChanged:if(receipt.op&&receipt.op.indexOf(gameId+"_")===0)pending=false
    onVisibleChanged:if(!visible){helpOpen=false;setupOpen=false}
    data:[
    Text {id:headline;objectName:frame.gameId+"Summary";anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;height:62*frame.unit;text:frame.summary;font.family:"Noto Serif";font.pixelSize:29*frame.unit;font.bold:true;color:"#171713";elide:Text.ElideRight},
    Item {id:body;anchors.top:headline.bottom;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:footer.top;anchors.bottomMargin:16*frame.unit
        MouseArea {anchors.fill:parent;z:1000;visible:!frame.ready;preventStealing:true}
    },
    Row {
        id:footer;anchors.bottom:parent.bottom;anchors.left:parent.left;spacing:14*frame.unit;height:62*frame.unit
        ArcadeButton {objectName:frame.gameId+"New";text:"NEW GAME";unit:frame.unit;width:175*frame.unit;enabled:!frame.busy;inputBlocked:frame.pending;onClicked:frame.setup(false)}
        ArcadeButton {objectName:frame.gameId+"Undo";visible:frame.gameId!=="hollowkeep";text:"UNDO";unit:frame.unit;width:130*frame.unit;enabled:!frame.busy&&frame.undoAvailable;inputBlocked:frame.pending;onClicked:frame.submit({op:frame.gameId+"_undo"})}
        ArcadeButton {objectName:frame.gameId+"Extra";visible:frame.extraLabel!=="";text:frame.extraLabel;unit:frame.unit;width:215*frame.unit;onClicked:frame.extra()}
        ArcadeButton {objectName:frame.gameId+"Retry";visible:frame.started;text:"REPLAY SEED";unit:frame.unit;width:185*frame.unit;enabled:!frame.busy;inputBlocked:frame.pending;onClicked:frame.setup(true)}
        ArcadeButton {objectName:frame.gameId+"Help";text:"HOW TO PLAY";unit:frame.unit;width:195*frame.unit;onClicked:frame.helpOpen=true}
    },
    Rectangle {
        visible:!frame.started;anchors.fill:body;color:"#f6f5f0";z:3
        Column {anchors.centerIn:parent;spacing:35*frame.unit;width:700*frame.unit
            BoardGlyph {anchors.horizontalCenter:parent.horizontalCenter;width:220*frame.unit;height:width;kind:frame.gameId==="hollowkeep"?"player":frame.gameId==="ironbound"?"mech0":"city"}
            Text {width:parent.width;text:frame.title;font.family:"Noto Serif";font.pixelSize:52*frame.unit;font.bold:true;horizontalAlignment:Text.AlignHCenter;color:"#171713"}
            ArcadeButton {objectName:frame.gameId+"Begin";anchors.horizontalCenter:parent.horizontalCenter;text:"START GAME";width:300*frame.unit;height:85*frame.unit;unit:frame.unit;primary:true;enabled:frame.ready;onClicked:frame.setup(false)}
        }
    },
    ArcadeSheet {
        objectName:frame.gameId+"Setup";visible:frame.setupOpen;anchors.fill:parent;unit:frame.unit;title:frame.retry?"REPLAY SEED":"NEW GAME";closeLabel:"CANCEL";onDismissed:frame.setupOpen=false
        Column {anchors.centerIn:parent;width:Math.min(parent.width,1000*frame.unit);spacing:28*frame.unit
            Text {width:parent.width;text:frame.started&&!frame.finished?"Replace your current run?":frame.title;font.family:"Noto Serif";font.pixelSize:40*frame.unit;font.bold:true;color:"#171713";wrapMode:Text.WordWrap}
            Text {visible:frame.retry;text:"Seed "+(frame.game.seed||1);font.pixelSize:24*frame.unit;color:"#68665f"}
            Row {visible:frame.gameId!=="hearthlands";spacing:20*frame.unit
                Repeater {model:["standard","relaxed"];ArcadeButton {required property string modelData;objectName:frame.gameId+"Level-"+modelData;unit:frame.unit;width:250*frame.unit;text:modelData.toUpperCase();primary:frame.setupDifficulty===modelData;onClicked:frame.setupDifficulty=modelData}}
            }
            Text {visible:frame.gameId!=="hearthlands";width:parent.width;text:frame.setupDifficulty==="relaxed"?(frame.gameId==="hollowkeep"?"More health. Gentler enemies.":"More settlement health."):"The standard challenge.";font.pixelSize:23*frame.unit;color:"#68665f"}
            Row {visible:frame.gameId==="hollowkeep";spacing:20*frame.unit
                Repeater {model:["vanguard","ember","shade"];ArcadeButton {required property string modelData;objectName:"starter-"+modelData;unit:frame.unit;width:290*frame.unit;text:modelData.toUpperCase();primary:frame.setupStarter===modelData;onClicked:frame.setupStarter=modelData}}
            }
            Text {visible:frame.gameId==="hollowkeep";width:parent.width;text:frame.setupStarter==="vanguard"?"Melee, armor, and heavy blows.":frame.setupStarter==="ember"?"Ranged magic, burn, and frost.":"Quick attacks and nimble movement.";font.pixelSize:23*frame.unit;color:"#68665f"}
            ArcadeButton {objectName:frame.gameId+"Start";text:frame.started&&!frame.finished?"REPLACE & START":"START GAME";unit:frame.unit;width:330*frame.unit;height:85*frame.unit;primary:true;enabled:frame.ready;onClicked:frame.start()}
        }
    },
    ArcadeSheet {
        objectName:frame.gameId+"Guide";visible:frame.helpOpen;anchors.fill:parent;unit:frame.unit;title:"HOW TO PLAY";onDismissed:frame.helpOpen=false
        Flickable {anchors.fill:parent;contentWidth:width;contentHeight:instructions.height;clip:true;boundsBehavior:Flickable.StopAtBounds
            Column {id:instructions;width:parent.width;spacing:28*frame.unit
                Repeater {model:frame.guide;Row {required property var modelData;width:instructions.width;spacing:30*frame.unit
                    BoardGlyph {width:92*frame.unit;height:width;kind:modelData.art||"player"}
                    Column {width:parent.width-122*frame.unit;spacing:8*frame.unit
                        Text {width:parent.width;text:modelData.title;font.family:"Noto Serif";font.pixelSize:30*frame.unit;font.bold:true;color:"#171713";wrapMode:Text.WordWrap}
                        Text {width:parent.width;text:modelData.text;font.family:"Noto Sans";font.pixelSize:25*frame.unit;color:"#44443b";wrapMode:Text.WordWrap;lineHeight:1.3}
                    }
                }}
            }
        }
    }
    ]
}
