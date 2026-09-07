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
    property var rules:[]
    property bool isDeal:true
    property bool pending:false
    property bool setupOpen:false
    property bool rulesOpen:false
    property bool restarting:false
    property int drawMode:1
    readonly property bool started:!!game.started
    readonly property bool finished:!!game.finished
    readonly property bool ready:!busy&&!pending
    default property alias contents:body.data
    property alias body:body
    signal command(var value)
    function submit(value){if(!ready)return;value.revision=game.revision||0;value.id=gameId+"-"+value.revision+"-"+value.op;pending=true;command(value)}
    function setup(restart){restarting=restart;drawMode=game.draw||1;setupOpen=true}
    function start(){
        var c={op:gameId+(restarting?"_restart":"_new")}
        if(!restarting){c.seed=1+Math.floor(Date.now()%4294967294);if(gameId==="solitaire")c.draw=drawMode}
        setupOpen=false;submit(c)
    }
    onGameChanged:pending=false
    onReceiptChanged:if(receipt.op&&receipt.op.indexOf(gameId+"_")===0)pending=false
    data:[
        Text {id:summary;objectName:frame.gameId+"Summary";anchors.top:parent.top;width:parent.width;height:62*frame.unit;visible:frame.started;text:frame.summary;font.family:"Noto Serif";font.pixelSize:28*frame.unit;color:"#33332c";elide:Text.ElideRight},
        Item {id:body;anchors.top:summary.bottom;anchors.bottom:footer.top;anchors.bottomMargin:24*frame.unit;width:parent.width
            MouseArea {anchors.fill:parent;z:1000;visible:!frame.ready;preventStealing:true}
        },
        Item {id:footer;anchors.bottom:parent.bottom;width:parent.width;height:62*frame.unit
            Row {spacing:16*frame.unit
                ArcadeButton {objectName:frame.gameId+"New";unit:frame.unit;width:180*frame.unit;text:frame.isDeal?"NEW DEAL":"NEW GAME";enabled:!frame.busy;inputBlocked:frame.pending;onClicked:frame.setup(false)}
                ArcadeButton {objectName:frame.gameId+"Undo";unit:frame.unit;width:130*frame.unit;text:"UNDO";enabled:!frame.busy&&!!frame.game.canUndo;inputBlocked:frame.pending;onClicked:frame.submit({op:frame.gameId+"_undo"})}
                ArcadeButton {objectName:frame.gameId+"Restart";visible:frame.isDeal&&frame.started;unit:frame.unit;width:190*frame.unit;text:"RESTART DEAL";enabled:!frame.busy;inputBlocked:frame.pending;onClicked:frame.setup(true)}
            }
            ArcadeButton {objectName:frame.gameId+"Rules";anchors.right:parent.right;unit:frame.unit;width:130*frame.unit;text:"RULES";onClicked:frame.rulesOpen=true}
        },
        Rectangle {visible:!frame.started;anchors.fill:body;color:"#f6f5f0"
            Column {anchors.centerIn:parent;spacing:40*frame.unit;width:parent.width
                Text {width:parent.width;text:frame.title;font.family:"Noto Serif";font.pixelSize:54*frame.unit;horizontalAlignment:Text.AlignHCenter;color:"#171713"}
                ArcadeButton {objectName:frame.gameId+"Begin";anchors.horizontalCenter:parent.horizontalCenter;unit:frame.unit;width:285*frame.unit;height:80*frame.unit;text:frame.isDeal?"DEAL":"START GAME";primary:true;enabled:frame.ready;onClicked:frame.setup(false)}
            }
        },
        ArcadeSheet {objectName:frame.gameId+"Setup";visible:frame.setupOpen;anchors.fill:parent;unit:frame.unit;title:frame.restarting?"RESTART DEAL":frame.isDeal?"NEW DEAL":"NEW GAME";closeLabel:"CANCEL";onDismissed:frame.setupOpen=false
            Column {anchors.centerIn:parent;width:Math.min(parent.width,950*frame.unit);spacing:36*frame.unit
                Text {width:parent.width;text:frame.started&&!frame.finished?(frame.restarting?"Restart this deal?":frame.isDeal?"Replace your current deal?":"Replace your current scorecard?"):frame.title;font.family:"Noto Serif";font.pixelSize:40*frame.unit;color:"#171713";wrapMode:Text.WordWrap}
                Row {visible:frame.gameId==="solitaire"&&!frame.restarting;spacing:22*frame.unit
                    Repeater {model:[1,3];ArcadeButton {required property int modelData;objectName:"solitaireDraw-"+modelData;unit:frame.unit;width:260*frame.unit;text:modelData===1?"DRAW ONE":"DRAW THREE";primary:frame.drawMode===modelData;onClicked:frame.drawMode=modelData}}
                }
                ArcadeButton {objectName:frame.gameId+"Start";unit:frame.unit;width:300*frame.unit;height:80*frame.unit;text:frame.restarting?"RESTART DEAL":frame.started&&!frame.finished?"REPLACE & START":frame.isDeal?"DEAL":"START GAME";primary:true;enabled:frame.ready;onClicked:frame.start()}
            }
        },
        ArcadeSheet {objectName:frame.gameId+"Guide";visible:frame.rulesOpen;anchors.fill:parent;unit:frame.unit;title:frame.title.toUpperCase()+" · RULES";onDismissed:frame.rulesOpen=false
            Flickable {anchors.fill:parent;contentWidth:width;contentHeight:instructions.height;clip:true;boundsBehavior:Flickable.StopAtBounds
                Column {id:instructions;width:parent.width;spacing:30*frame.unit
                    Repeater {model:frame.rules;Column {required property var modelData;width:instructions.width;spacing:10*frame.unit
                        Text {width:parent.width;text:modelData.title;font.family:"Noto Serif";font.pixelSize:32*frame.unit;font.bold:true;color:"#171713";wrapMode:Text.WordWrap}
                        Text {width:parent.width;text:modelData.text;font.pixelSize:26*frame.unit;lineHeight:1.25;color:"#44443b";wrapMode:Text.WordWrap}
                    }}
                }
            }
        }
    ]
}
