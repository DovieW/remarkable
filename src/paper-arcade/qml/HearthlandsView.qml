// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15
import "HexRules.js" as Rules
GameFrame {
    id:view;objectName:"hearthlandsView";gameId:"hearthlands";title:"Hearthlands";undoAvailable:!!game.canUndo
    summary:"Tiles "+(game.placed||0)+" / 40     Score "+(game.score||0)+"     Best "+(game.best||0)
    property int slot:0
    property int tileRotation:0
    property int target:-1
    property int goalDetail:-1
    readonly property bool stacked:body.width<body.height
    readonly property var prediction:Rules.preview(game,target,slot,tileRotation)
    guide:[
        {art:"city",title:"Build a little world",text:"Place 40 tiles to make a landscape. Choose one of the three offered tiles, rotate it, then tap an outlined space beside your existing landscape. PLACE confirms it. The empty board dots mark the world's boundary."},
        {art:"water",title:"Match the edges",text:"Forests have trees, villages have roofs, fields have rows, and water has waves. Each matching shared edge earns 2 points. Matching all six edges adds 12 more. Mismatched edges are legal and cost nothing."},
        {art:"chest",title:"Connect bigger regions",text:"Three objectives ask for connected regions of a particular terrain. Matching edges join regions. Reach at least the requested number of tiles to earn 20 plus 5 times the target. Completed objectives are replaced with fresh ones. Tap an objective for its exact reward."},
        {art:"rest",title:"Take your time",text:"The preview shows points and objective progress before you place. UNDO reverses your last placement, including its replacement tile and random state. There is no timer and no losing condition. After 40 placements, your landscape stays on screen."},
        {art:"stairs",title:"Come back later",text:"Every placement is saved. ARCADE returns to the game menu; EXIT returns to AppLoad. REPLAY SEED starts the same tile sequence, with confirmation before replacing an unfinished landscape."}
    ]
    onGameChanged:{pending=false;target=-1;tileRotation=0}
    function pick(p){if((game.cells||[])[p]&&game.cells[p].legal)target=p}
    Item {
        id:mapArea;width:view.stacked?parent.width:Math.min(parent.width*.65,parent.height*1.12);height:view.stacked?view.body.height*.55:Math.min(parent.height,width/1.12)
        Rectangle {id:board;objectName:"hearthlandsBoard";anchors.fill:parent;color:"#f9f8ee";border.color:"#d3d7c7";radius:12*view.unit
            readonly property real hexRadius:Math.min(width/(11*Math.sqrt(3)),height/17)-2*view.unit
            Repeater {model:view.game.cells||[]
                HexTile {id:cell;required property var modelData;required property int index;objectName:"hearthCell-"+index;unit:view.unit
                    width:Math.sqrt(3)*board.hexRadius;height:2*board.hexRadius;x:board.width/2+Math.sqrt(3)*(modelData.q+modelData.r/2)*board.hexRadius-width/2;y:board.height/2+1.5*modelData.r*board.hexRadius-height/2
                    edges:view.target===index?Rules.edges((view.game.offer||[])[view.slot],view.tileRotation):modelData.edges;allowed:modelData.legal;selected:view.target===index
                    MouseArea {anchors.fill:parent;enabled:cell.modelData.legal
                        onPressed:function(mouse){var dx=Math.abs(mouse.x-width/2),dy=Math.abs(mouse.y-height/2);if(dy>height/2-dx/Math.sqrt(3))mouse.accepted=false}
                        onClicked:view.pick(cell.index)
                    }
                }
            }
        }
    }
    Column {
        id:panel;x:view.stacked?0:mapArea.width+28*view.unit;y:view.stacked?mapArea.height+18*view.unit:0;width:parent.width-x;spacing:24*view.unit
        Text {visible:view.finished;width:parent.width;text:"A landscape worth keeping.";font.family:"Noto Serif";font.pixelSize:36*view.unit;font.bold:true;color:"#2b3920";wrapMode:Text.WordWrap}
        Grid {width:parent.width;columns:view.stacked?3:1;spacing:12*view.unit
            Repeater {model:view.game.objectives||[]
                Rectangle {required property var modelData;required property int index;objectName:"hearthGoal-"+index;width:view.stacked?(panel.width-24*view.unit)/3:panel.width;height:83*view.unit;color:"#edf0e1";border.color:"#c5cdb6";radius:7*view.unit
                    Text {anchors.left:parent.left;anchors.verticalCenter:parent.verticalCenter;anchors.leftMargin:16*view.unit;text:Rules.names[modelData.terrain];font.family:"Noto Serif";font.pixelSize:27*view.unit;font.bold:true;color:"#324226"}
                    Text {anchors.right:parent.right;anchors.rightMargin:16*view.unit;anchors.verticalCenter:parent.verticalCenter;text:(view.prediction.legal&&view.prediction.progress[index]!==modelData.progress?modelData.progress+" → "+view.prediction.progress[index]:modelData.progress)+" / "+modelData.target;font.pixelSize:25*view.unit;color:"#324226"}
                    MouseArea {anchors.fill:parent;onClicked:view.goalDetail=index}
                }
            }
        }
        Row {visible:!view.finished;width:parent.width;spacing:12*view.unit
            Repeater {model:view.game.offer||[]
                Rectangle {required property int modelData;required property int index;objectName:"hearthOffer-"+index;width:(panel.width-24*view.unit)/3;height:220*view.unit;color:view.slot===index?"#e4ead6":"#fffdf5";border.color:view.slot===index?"#435a33":"#c9d0bd";border.width:view.slot===index?3*view.unit:1;radius:9*view.unit
                    HexTile {anchors.top:parent.top;anchors.topMargin:10*view.unit;anchors.horizontalCenter:parent.horizontalCenter;width:140*view.unit;height:155*view.unit;unit:view.unit;edges:Rules.edges(modelData,view.slot===index?view.tileRotation:0)}
                    Text {anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom;anchors.margins:10*view.unit;text:Rules.title(modelData);font.pixelSize:19*view.unit;horizontalAlignment:Text.AlignHCenter;color:"#334628";wrapMode:Text.WordWrap}
                    MouseArea {anchors.fill:parent;onClicked:{view.slot=index;view.tileRotation=0}}
                }
            }
        }
        Row {visible:!view.finished;spacing:14*view.unit
            ArcadeButton {objectName:"hearthRotateLeft";unit:view.unit;width:200*view.unit;text:"ROTATE LEFT";onClicked:view.tileRotation=(view.tileRotation+5)%6}
            ArcadeButton {objectName:"hearthRotateRight";unit:view.unit;width:200*view.unit;text:"ROTATE RIGHT";onClicked:view.tileRotation=(view.tileRotation+1)%6}
        }
        Row {visible:!view.finished;spacing:20*view.unit
            ArcadeButton {objectName:"hearthPlace";unit:view.unit;width:200*view.unit;text:"PLACE";primary:true;enabled:view.prediction.legal;onClicked:view.submit({op:"hearthlands_place",cell:view.target,slot:view.slot,rotation:view.tileRotation})}
            Text {objectName:"hearthPreview";anchors.verticalCenter:parent.verticalCenter;text:view.prediction.legal?"+"+view.prediction.points+" points":"Choose a space";font.family:"Noto Serif";font.pixelSize:28*view.unit;font.bold:true;color:"#34462a"}
        }
    }
    ArcadeSheet {visible:view.goalDetail>=0;anchors.fill:parent;unit:view.unit;title:"LANDSCAPE OBJECTIVE";onDismissed:view.goalDetail=-1
        Column {anchors.centerIn:parent;width:parent.width;spacing:30*view.unit
            Text {width:parent.width;text:{var g=(view.game.objectives||[])[view.goalDetail];return g?"Connect at least "+g.target+" "+Rules.names[g.terrain].toLowerCase()+" tiles." :""}
                font.family:"Noto Serif";font.pixelSize:40*view.unit;font.bold:true;color:"#2b3920";wrapMode:Text.WordWrap}
            Text {width:parent.width;text:{var g=(view.game.objectives||[])[view.goalDetail];return g?"Largest region: "+g.progress+"\nReward: "+(20+5*g.target)+" points":""}
                font.pixelSize:29*view.unit;color:"#536349";wrapMode:Text.WordWrap}
        }
    }
}
