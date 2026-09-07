// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15
GameFrame {
    id:view;objectName:"ironboundView";gameId:"ironbound";title:"Ironbound"
    summary:"Mission "+(game.mission||1)+" / 3     Turn "+(game.turn||1)+" / 5     Settlement "+(game.city||0)
    undoAvailable:!!game.canUndo
    property int unitIndex:0
    property int target:-1
    property string action:"move"
    readonly property bool stacked:body.width<body.height
    readonly property var mech:(game.mechs||[])[unitIndex]||({})
    readonly property var valid:action==="move"?mech.moves||[]:mech.targets||[]
    readonly property bool canCommit:game.phase==="battle"&&valid.indexOf(target)>=0
    guide:[
        {art:"city",title:"Hold for five turns",text:"Defend three settlements in one campaign. Each mission lasts five turns; surviving enemies do not prevent victory. Settlement health carries between missions. Lose if it reaches zero or all three mechs are destroyed."},
        {art:"mech0",title:"Three mechs, two actions each",text:"Select a mech, choose MOVE or WEAPON, then a highlighted space. The large action button commits it. Each mech can move up to 3 spaces once and fire once, in either order. Tap another mech or its squad card to switch."},
        {art:"mech1",title:"Push, pull, protect",text:"Brawler deals 2 damage and pushes adjacent targets. Lancer fires down a straight line for 2 damage and pushes. Anchor pulls the first target within 4 spaces and deals 1 damage. Weapons hit the first unit or settlement, so watch friendly fire."},
        {art:"water",title:"Let the terrain help",text:"Water destroys pushed units. A push into an obstacle or occupied space deals 1 collision damage to both sides. Rocks block movement and attacks. Mechs cannot walk through water, settlements, or other units."},
        {art:"enemy2",title:"Read the whole turn",text:"Hatched paths show enemy attacks. Their small numbers show resolution order. Pushing an enemy moves its attack origin but preserves direction. END TURN resolves attacks in that order, then enemies advance, marked reinforcements arrive, and new attacks are revealed. Blocking a spawn deals 1 damage to its blocker and prevents that reinforcement."},
        {art:"mech2",title:"Experiment safely",text:"UNDO reverses actions within your current turn, including damage and random state. END TURN commits them. Between missions, choose one mech upgrade: +1 weapon damage, +1 range, or +2 maximum health. All three mechs are repaired and redeployed for the next mission."},
        {art:"stairs",title:"Your campaign is saved",text:"Every committed action saves automatically. ARCADE returns to the menu; EXIT goes to AppLoad. REPLAY SEED repeats the same initial campaign setup. It asks before replacing your current run."}
    ]
    function enemy(p){var a=game.enemies||[];for(var i=0;i<a.length;i++)if(a[i].pos===p)return a[i];return null}
    function unitAt(p){var a=game.mechs||[];for(var i=0;i<a.length;i++)if(a[i].pos===p&&a[i].hp>0)return i;return -1}
    function wave(p){return (game.incoming||[]).some(function(e){return e.pos===p})}
    function danger(p){return (game.enemies||[]).some(function(e){return (e.attack||[]).indexOf(p)>=0})}
    function pushed(){if(!canCommit||action!=="weapon")return -1;var delta=mech.pos%6===target%6?(target>mech.pos?6:-6):(target>mech.pos?1:-1);if(unitIndex===2)delta=-delta;var p=target+delta;return p>=0&&p<36&&Math.abs(p%6-target%6)+Math.abs(Math.floor(p/6)-Math.floor(target/6))===1?p:-1}
    function prediction(){
        if(target<0)return action==="move"?"Choose a destination":"Choose a target"
        if(action==="move")return canCommit?"Move "+(mech.name||"mech"):"Choose a highlighted space"
        if(!canCommit){var e=enemy(target);return e?["Biter","Spitter","Charger"][e.type]+" · "+e.hp+" health · "+e.damage+" damage":"Choose a highlighted target"}
        var amount=(unitIndex===2?1:2)+(mech.power||0),p=pushed(),e2=enemy(target),left=e2?Math.max(0,e2.hp-amount):0
        var text=(!e2?"FRIENDLY FIRE · ":"")+amount+" damage"
        if(!e2||left>0){text+=unitIndex===2?" · pull":" · push";if(p<0||(game.board||[])[p]===1||(game.board||[])[p]===2||unitAt(p)>=0||enemy(p))text+=" · collision +1";else if((game.board||[])[p]===3)text+=" · into water"}
        return text
    }
    onGameChanged:{
        pending=false;target=-1
        // Read the new snapshot directly: the derived mech binding can still
        // refer to the previous snapshot inside this signal handler.
        var current=(game.mechs||[])[unitIndex]
        if(game.phase==="battle"&&current){if(current.moved&&!current.acted)action="weapon";else if(!current.moved)action="move"}
    }
    Item {
        id:mapArea;width:view.stacked?parent.width:Math.min(parent.width*.58,parent.height);height:board.height
        Rectangle {
            id:board;objectName:"ironboundBoard";anchors.horizontalCenter:parent.horizontalCenter;width:view.stacked?Math.min(parent.width,view.body.height*.55):parent.width;height:width;color:"#e0e0d4";radius:9*view.unit;clip:true
            Grid {anchors.fill:parent;columns:6
                Repeater {model:36
                    Rectangle {
                        id:cell;required property int index
                        readonly property int terrain:(view.game.board||[])[index]||0
                        readonly property var foe:view.enemy(index)
                        readonly property int friendIndex:view.unitAt(index)
                        readonly property bool selected:friendIndex===view.unitIndex&&friendIndex>=0
                        readonly property bool allowed:view.valid.indexOf(index)>=0
                        objectName:"ironCell-"+index;width:board.width/6;height:width
                        color:cell.selected?"#d6dac6":terrain===3?"#dce0da":terrain===1?"#deded0":view.target===index?"#e6e8da":"#fffdf5"
                        border.color:view.target===index||cell.selected?"#202719":allowed?"#899177":"#d9dacf";border.width:view.target===index||cell.selected?4*view.unit:allowed?2*view.unit:1
                        Canvas {id:hatch;anchors.fill:parent;visible:view.danger(cell.index)
                            onWidthChanged:requestPaint()
                            onPaint:{var c=getContext("2d");c.clearRect(0,0,width,height);c.strokeStyle="#b2b6a3";c.lineWidth=1.5*view.unit;for(var i=-height;i<width;i+=22*view.unit){c.beginPath();c.moveTo(i,0);c.lineTo(i+height,height);c.stroke()}}
                        }
                        BoardGlyph {anchors.fill:parent;anchors.margins:17*view.unit;visible:cell.friendIndex>=0||!!cell.foe||cell.terrain>0;kind:cell.friendIndex>=0?"mech"+cell.friendIndex:cell.foe?"enemy"+cell.foe.type:["","rock","city","water"][cell.terrain]}
                        Rectangle {visible:view.wave(cell.index);anchors.top:parent.top;anchors.horizontalCenter:parent.horizontalCenter;width:parent.width*.62;height:26*view.unit;color:"#e2e5d6";border.color:"#6a7258"
                            Text {anchors.centerIn:parent;text:"INCOMING";font.pixelSize:13*view.unit;font.bold:true;color:"#343c28"}
                        }
                        Text {anchors.bottom:parent.bottom;anchors.right:parent.right;anchors.margins:6*view.unit;text:cell.friendIndex>=0?(view.game.mechs[cell.friendIndex].hp+" HP"):cell.foe?cell.foe.hp+" HP":"";font.pixelSize:22*view.unit;font.bold:true;color:"#1c2415";style:Text.Outline;styleColor:"#fffdf5"}
                        Text {anchors.top:parent.top;anchors.left:parent.left;anchors.margins:7*view.unit;visible:!!cell.foe;text:cell.foe?(cell.foe.order+" "+(cell.foe.direction===6?"↓":cell.foe.direction===-6?"↑":cell.foe.direction===1?"→":"←")):"";font.pixelSize:22*view.unit;font.bold:true;color:"#242c1a"}
                        Text {anchors.centerIn:parent;visible:view.canCommit&&view.action==="weapon"&&view.pushed()===cell.index;text:"×";font.pixelSize:66*view.unit;font.bold:true;color:"#202719"}
                        MouseArea {anchors.fill:parent;onClicked:{if(cell.friendIndex>=0&&!(view.action==="weapon"&&view.valid.indexOf(cell.index)>=0)){view.unitIndex=cell.friendIndex;view.target=-1;view.action=view.mech.moved?"weapon":"move"}else view.target=cell.index}}
                    }
                }
            }
        }
    }
    Column {
        id:panel;x:view.stacked?0:mapArea.width+28*view.unit;y:view.stacked?mapArea.height+15*view.unit:0;width:parent.width-x;spacing:20*view.unit
        Text {visible:view.finished;width:parent.width;text:view.game.phase==="won"?"Three settlements saved.":"The defense has fallen.";font.family:"Noto Serif";font.pixelSize:37*view.unit;font.bold:true;wrapMode:Text.WordWrap;color:"#202719"}
        Text {visible:view.finished;text:"Score "+(view.game.score||0)+"     Best "+(view.game.best||0);font.pixelSize:26*view.unit;color:"#4e5743"}
        Grid {width:parent.width;columns:view.stacked?3:1;spacing:12*view.unit
            Repeater {model:view.game.mechs||[]
                Rectangle {required property var modelData;required property int index;objectName:"ironUnit-"+index;width:view.stacked?(panel.width-24*view.unit)/3:panel.width;height:105*view.unit;color:view.unitIndex===index?"#e0e5d0":"#fffdf5";border.color:view.unitIndex===index?"#344028":"#b4baa6";border.width:2*view.unit;radius:8*view.unit
                    BoardGlyph {anchors.left:parent.left;anchors.verticalCenter:parent.verticalCenter;width:80*view.unit;height:width;kind:"mech"+index;opacity:modelData.hp>0?1:.3}
                    Column {anchors.left:parent.left;anchors.leftMargin:85*view.unit;anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter;spacing:8*view.unit
                        Text {text:modelData.name+" · "+modelData.hp+" HP";font.family:"Noto Serif";font.pixelSize:26*view.unit;font.bold:true;color:"#202719"}
                        Text {text:modelData.hp===0?"Destroyed":(modelData.moved?"Moved":"Move ready")+" · "+(modelData.acted?"Fired":"Weapon ready");font.pixelSize:18*view.unit;color:"#58634a"}
                    }
                    MouseArea {anchors.fill:parent;onClicked:{view.unitIndex=index;view.target=-1;view.action=modelData.moved?"weapon":"move"}}
                }
            }
        }
        Row {visible:!view.finished;spacing:14*view.unit
            ArcadeButton {objectName:"ironMoveMode";unit:view.unit;width:175*view.unit;text:"MOVE";primary:view.action==="move";onClicked:{view.action="move";view.target=-1}}
            ArcadeButton {objectName:"ironWeaponMode";unit:view.unit;width:175*view.unit;text:"WEAPON";primary:view.action==="weapon";onClicked:{view.action="weapon";view.target=-1}}
        }
        Text {objectName:"ironPrediction";visible:!view.finished;width:parent.width;height:75*view.unit;text:view.prediction();font.pixelSize:25*view.unit;wrapMode:Text.WordWrap;color:"#333d28"}
        Row {visible:!view.finished;spacing:14*view.unit
            ArcadeButton {objectName:"ironCommit";unit:view.unit;width:180*view.unit;text:view.action==="move"?"MOVE":"FIRE";primary:true;enabled:view.canCommit;onClicked:view.submit({op:view.action==="move"?"ironbound_move":"ironbound_fire",unit:view.unitIndex,target:view.target})}
            ArcadeButton {objectName:"ironEnd";unit:view.unit;width:200*view.unit;text:"END TURN";enabled:view.game.phase==="battle";suppressDoubleClick:true;onClicked:view.submit({op:"ironbound_end"})}
        }
        Text {width:parent.width;text:(view.game.report||[]).join(" · ");font.pixelSize:20*view.unit;wrapMode:Text.WordWrap;color:"#68715c"}
    }
    ArcadeSheet {visible:view.game.phase==="upgrade";anchors.fill:parent;unit:view.unit;title:"SETTLEMENT DEFENDED";closeLabel:"CHOOSE UPGRADE"
        Column {anchors.centerIn:parent;width:parent.width;spacing:30*view.unit
            Text {width:parent.width;text:"Upgrade one mech for the next mission.";font.family:"Noto Serif";font.pixelSize:35*view.unit;wrapMode:Text.WordWrap;color:"#202719"}
            Row {spacing:20*view.unit
                Repeater {model:["Brawler","Lancer","Anchor"];ArcadeButton {required property string modelData;required property int index;unit:view.unit;width:270*view.unit;text:modelData.toUpperCase();primary:view.unitIndex===index;onClicked:view.unitIndex=index}}
            }
            Row {spacing:20*view.unit
                Repeater {model:["DAMAGE +1","RANGE +1","HEALTH +2"];ArcadeButton {required property string modelData;required property int index;objectName:"ironUpgrade-"+index;unit:view.unit;width:270*view.unit;height:95*view.unit;text:modelData;onClicked:view.submit({op:"ironbound_upgrade",unit:view.unitIndex,upgrade:index})}}
            }
        }
    }
}
