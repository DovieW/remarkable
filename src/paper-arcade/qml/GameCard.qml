// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15
Rectangle {
    id:card
    property var info:({})
    property real unit:1
    property bool selected:false
    property bool available:true
    signal clicked
    width:240*unit;height:185*unit;radius:9*unit;color:selected?"#25261f":"#fffef8";border.color:selected?"#25261f":"#8f9084";border.width:selected?4*unit:2*unit
    Text {anchors.top:parent.top;anchors.left:parent.left;anchors.right:cost.left;anchors.margins:16*card.unit;text:card.info.name||"";font.family:"Noto Serif";font.pixelSize:24*card.unit;font.bold:true;wrapMode:Text.WordWrap;color:card.selected?"#fffef8":"#25261f"}
    Rectangle {id:cost;visible:card.info.cost!==undefined;anchors.top:parent.top;anchors.right:parent.right;anchors.margins:12*card.unit;width:36*card.unit;height:width;radius:width/2;color:card.selected?"#fffef8":"#25261f"
        Text {anchors.centerIn:parent;text:card.info.cost===undefined?"":card.info.cost;font.pixelSize:22*card.unit;font.bold:true;color:card.selected?"#25261f":"#fffef8"}
    }
    Text {anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom;anchors.margins:16*card.unit;text:card.info.detail||"";font.pixelSize:20*card.unit;wrapMode:Text.WordWrap;color:card.selected?"#fffef8":"#46483d"}
    opacity:available?1:.42
    MouseArea {anchors.fill:parent;onClicked:card.clicked()}
}
