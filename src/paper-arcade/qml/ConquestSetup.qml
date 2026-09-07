// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15
Rectangle {
    id:setup;objectName:"conquestSetup";color:"#f6f5f0"
    property real unit:1
    property string scenario:"frontier"
    property string difficulty:"standard"
    signal dismissed
    signal started(string scenario,string difficulty)
    MouseArea {anchors.fill:parent}
    Text {id:title;anchors.left:parent.left;anchors.top:parent.top;text:"New game";font.family:"Noto Serif";font.pixelSize:38*setup.unit;font.bold:true;color:"#171713"}
    ArcadeButton {objectName:"keepConquest";anchors.right:parent.right;anchors.top:parent.top;text:"KEEP PLAYING";width:210*setup.unit;unit:setup.unit;onClicked:setup.dismissed()}
    Flickable {
        anchors.top:title.bottom;anchors.topMargin:30*setup.unit;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:footer.top;anchors.bottomMargin:20*setup.unit
        contentWidth:width;contentHeight:choices.height;clip:true;boundsBehavior:Flickable.StopAtBounds
        Column {
            id:choices;width:Math.min(parent.width,1160*setup.unit);spacing:18*setup.unit
            Text {text:"CHOOSE YOUR START";font.pixelSize:19*setup.unit;font.bold:true;color:"#68665f"}
            Repeater {
                model:[
                    {id:"frontier",name:"Frontier",description:"One world each. Explore and capture nine neutral worlds."},
                    {id:"empires",name:"Three Empires",description:"Three worlds each. Larger fleets and multiple fronts from turn one."},
                    {id:"outpost",name:"Last Outpost",description:"Your 60-ship stronghold against two rivals with two worlds each."}
                ]
                Rectangle {
                    required property var modelData
                    objectName:"scenario-"+modelData.id
                    width:choices.width;height:110*setup.unit;color:setup.scenario===modelData.id?"#171713":"white";border.color:"#171713";border.width:2*setup.unit;radius:8*setup.unit
                    Column {
                        anchors.fill:parent;anchors.margins:18*setup.unit;spacing:6*setup.unit
                        Text {width:parent.width;text:modelData.name;font.family:"Noto Serif";font.pixelSize:27*setup.unit;font.bold:true;color:setup.scenario===modelData.id?"white":"#171713"}
                        Text {width:parent.width;text:modelData.description;wrapMode:Text.WordWrap;font.pixelSize:21*setup.unit;color:setup.scenario===modelData.id?"white":"#68665f"}
                    }
                    MouseArea {anchors.fill:parent;onClicked:setup.scenario=modelData.id}
                }
            }
            Text {text:"DIFFICULTY";font.pixelSize:19*setup.unit;font.bold:true;color:"#68665f"}
            Row {
                width:parent.width;spacing:16*setup.unit
                Repeater {
                    model:[{id:"relaxed",name:"RELAXED"},{id:"standard",name:"STANDARD"},{id:"hard",name:"HARD"}]
                    ArcadeButton {required property var modelData;objectName:"difficulty-"+modelData.id;text:modelData.name;width:(choices.width-32*setup.unit)/3;unit:setup.unit;primary:setup.difficulty===modelData.id;onClicked:setup.difficulty=modelData.id}
                }
            }
            Text {width:parent.width;wrapMode:Text.WordWrap;text:setup.difficulty==="relaxed"?"Rivals produce 25% fewer ships. More room to learn.":setup.difficulty==="hard"?"Rivals produce 25% more ships. Keep your borders defended.":"Equal production rules for you and the rivals.";font.pixelSize:24*setup.unit;color:"#171713"}
            Text {width:parent.width;wrapMode:Text.WordWrap;text:"Every new game has a new map. Ship production bonuses are rounded down.";font.pixelSize:20*setup.unit;color:"#68665f"}
        }
    }
    Column {
        id:footer;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom;spacing:14*setup.unit
        Text {width:parent.width;text:"Starting replaces only your current Space Conquest game.";wrapMode:Text.WordWrap;font.pixelSize:22*setup.unit;color:"#68665f"}
        ArcadeButton {objectName:"startConquest";text:"START NEW GAME";width:340*setup.unit;unit:setup.unit;primary:true;onClicked:setup.started(setup.scenario,setup.difficulty)}
    }
}
