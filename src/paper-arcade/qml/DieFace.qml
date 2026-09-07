// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15
Rectangle {
    id:die;property int value:0;property bool held:false;property real unit:1
    color:held?"#e8e5da":"#fffef9";radius:14*unit;border.color:"#171713";border.width:held?5*unit:1.5*unit
    Canvas {id:pips;anchors.fill:parent;anchors.margins:16*die.unit;onWidthChanged:requestPaint();onHeightChanged:requestPaint()
        onPaint:{var c=getContext("2d");c.reset();c.fillStyle="#171713";var p=[];if(die.value%2)p.push([.5,.5]);if(die.value>=2){p.push([.16,.16]);p.push([.84,.84])}if(die.value>=4){p.push([.84,.16]);p.push([.16,.84])}if(die.value===6){p.push([.16,.5]);p.push([.84,.5])}for(var i=0;i<p.length;i++){c.beginPath();c.arc(p[i][0]*width,p[i][1]*height,Math.min(width,height)*.085,0,Math.PI*2);c.fill()}}
    }
    onValueChanged:pips.requestPaint()
}
