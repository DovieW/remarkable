// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15
Rectangle {
    id:sheet;color:"#f6f5f0";z:10
    property real unit:1
    property string title:""
    property string closeLabel:"BACK TO GAME"
    property alias body:body
    default property alias contents:body.data
    signal dismissed
    data:[
    MouseArea {anchors.fill:parent},
    Text {anchors.top:parent.top;anchors.left:parent.left;anchors.right:back.left;anchors.rightMargin:24*sheet.unit;text:sheet.title;font.family:"Noto Serif";font.pixelSize:38*sheet.unit;font.bold:true;color:"#171713";elide:Text.ElideRight},
    ArcadeButton {id:back;objectName:"closeSheet";anchors.top:parent.top;anchors.right:parent.right;unit:sheet.unit;width:235*sheet.unit;text:sheet.closeLabel;primary:true;onClicked:sheet.dismissed()},
    Item {id:body;anchors.top:parent.top;anchors.topMargin:95*sheet.unit;anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.right:parent.right}
    ]
}
