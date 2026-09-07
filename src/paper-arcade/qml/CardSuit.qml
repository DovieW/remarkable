// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15
Canvas {
    id:art
    property int suit:0
    property color ink:"#171713"
    property color paper:"white"
    onSuitChanged:requestPaint()
    onInkChanged:requestPaint()
    onPaperChanged:requestPaint()
    onWidthChanged:requestPaint()
    onHeightChanged:requestPaint()
    onPaint:{
        var c=getContext("2d");c.reset();c.scale(width/100,height/100);c.strokeStyle=ink;c.fillStyle=(suit===1||suit===2)?paper:ink;c.lineWidth=5;c.lineJoin="round";c.beginPath()
        if(suit===2){c.moveTo(50,5);c.lineTo(89,50);c.lineTo(50,95);c.lineTo(11,50);c.closePath()}
        else if(suit===1){c.moveTo(50,90);c.bezierCurveTo(37,71,6,48,8,28);c.bezierCurveTo(11,2,42,2,50,24);c.bezierCurveTo(58,2,89,2,92,28);c.bezierCurveTo(94,48,63,71,50,90);c.closePath()}
        else if(suit===0){c.moveTo(50,5);c.bezierCurveTo(42,25,6,45,9,65);c.bezierCurveTo(12,88,37,89,47,70);c.lineTo(37,96);c.lineTo(63,96);c.lineTo(53,70);c.bezierCurveTo(63,89,88,88,91,65);c.bezierCurveTo(94,45,58,25,50,5);c.closePath()}
        else {c.arc(50,27,22,0,Math.PI*2);c.moveTo(52,59);c.arc(29,59,23,0,Math.PI*2);c.moveTo(94,59);c.arc(71,59,23,0,Math.PI*2);c.moveTo(46,57);c.lineTo(36,96);c.lineTo(64,96);c.lineTo(54,57);c.closePath()}
        c.fill();c.stroke()
    }
}
