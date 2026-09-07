// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15
Rectangle {
    id:help;objectName:"conquestHelpPanel";color:"#f6f5f0"
    property real unit:1
    property var game:({})
    signal dismissed
    MouseArea {anchors.fill:parent}
    Text {id:title;anchors.left:parent.left;anchors.top:parent.top;text:"How to play";font.family:"Noto Serif";font.pixelSize:38*help.unit;font.bold:true;color:"#171713"}
    ArcadeButton {objectName:"closeConquestHelp";anchors.top:parent.top;anchors.right:parent.right;text:"BACK TO GAME";width:210*help.unit;unit:help.unit;primary:true;onClicked:help.dismissed()}
    Flickable {
        anchors.top:title.bottom;anchors.topMargin:32*help.unit;anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.right:parent.right
        contentWidth:width;contentHeight:guide.height;clip:true;boundsBehavior:Flickable.StopAtBounds
        Column {
            id:guide;width:Math.min(parent.width,1120*help.unit);spacing:26*help.unit
            Text {width:parent.width;text:"Outlast both rivals.";font.family:"Noto Serif";font.pixelSize:32*help.unit;font.bold:true;color:"#171713"}
            Text {width:parent.width;text:"There are twelve worlds. Capture more to grow your fleet. You win when neither rival has a planet or a fleet left; you do not need to conquer every neutral world.";wrapMode:Text.WordWrap;font.pixelSize:25*help.unit;color:"#171713"}
            Repeater {
                model:[
                    {title:"1. Choose a route",body:"Tap one of your dark, circle-badged worlds, then a destination. Attack a rival or neutral world, or reinforce one of your own. Tap another destination to compare routes; CLEAR starts over. Tap any world before choosing an origin to inspect it."},
                    {title:"2. Prepare your fleet",body:"Choose how many ships to send. The preview shows the arrival turn, defenders, their accuracy, and how many ships stay home. QUEUE reserves the fleet; it does not launch it. Open FLEETS to cancel queued orders."},
                    {title:"3. End the turn",body:"END TURN launches queued fleets, lets both rivals move, and advances time by one turn. Arriving fleets fight or reinforce first; owned worlds then produce ships. End a turn without sending anything to build up your forces."},
                    {title:"Read the map",body:"Letters identify worlds. The number below each world is its stationed ships, including ships reserved for queued orders. Circle = you, triangle = Rival I, square = Rival II, dot = neutral. Arrows show direction; dashed routes are queued or previews, solid routes are in flight."},
                    {title:"Plan the battle",body:"Longer routes take more turns. Neutral worlds do not grow until captured. Accuracy is each side's chance to destroy a ship in a combat round; your fleet keeps its launch world's accuracy. More ships help, but do not guarantee a win. A rival survives while it has a world or a fleet in flight."},
                    {title:"A good first move",body:"Compare nearby neutral worlds. Look for a small defending fleet and strong ship production, then send enough ships while keeping a reserve at home. Reinforce new captures before stretching farther."},
                    {title:"Try a different game",body:"NEW GAME lets you choose a starting scenario and difficulty. Frontier starts with one world each. Three Empires gives each side three worlds. Last Outpost gives you one stronghold against two expanding rivals. Difficulty changes rival ship production, not your own."}
                ]
                Column {
                    required property var modelData;width:guide.width;spacing:8*help.unit
                    Text {width:parent.width;text:modelData.title;font.family:"Noto Serif";font.pixelSize:28*help.unit;font.bold:true;color:"#171713"}
                    Text {width:parent.width;text:modelData.body;wrapMode:Text.WordWrap;font.pixelSize:24*help.unit;lineHeight:1.2;color:"#33332c"}
                }
            }
            Text {width:parent.width;text:"Progress saves after each action. This game works offline.\n"+
                ({frontier:"Frontier",empires:"Three Empires",outpost:"Last Outpost"}[help.game.scenario||"frontier"])+" · "+(help.game.difficulty||"standard")+" · seed "+(help.game.seed||1);wrapMode:Text.WordWrap;font.pixelSize:21*help.unit;color:"#68665f"}
        }
    }
}
