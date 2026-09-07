// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15
Rectangle {
    id:button
    property string text:""
    property bool primary:false
    // A brief save lock must not repaint the button as unavailable on e-ink.
    property bool inputBlocked:false
    property bool suppressDoubleClick:false
    property real unit:1
    signal clicked
    width:180*unit;height:62*unit;radius:5*unit
    color:(tap.pressed&&!inputBlocked)||primary?"#171713":"white"
    border.color:"#171713";border.width:2*unit
    opacity:enabled?1:0.35
    Text {anchors.fill:parent;anchors.margins:8*button.unit;text:button.text;horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter;font.family:"Noto Sans";font.pixelSize:19*button.unit;font.bold:true;color:button.primary||(tap.pressed&&!button.inputBlocked)?"white":"#171713";elide:Text.ElideRight}
    MouseArea {
        id:tap;anchors.fill:parent;onClicked:if(!button.inputBlocked)button.clicked()
        onDoubleClicked:function(mouse){mouse.accepted=button.suppressDoubleClick}
    }
}
