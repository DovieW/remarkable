// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15
Item {
    id:planet
    property int faction:3
    property int variant:0
    property string label:"A"
    property int ships:0
    property bool selected:false
    property bool destination:false
    property real unit:1
    signal clicked
    onFactionChanged:art.requestPaint()
    onVariantChanged:art.requestPaint()
    onSelectedChanged:art.requestPaint()
    onDestinationChanged:art.requestPaint()
    Canvas {
        id:art;anchors.fill:parent
        onWidthChanged:requestPaint()
        onHeightChanged:requestPaint()
        onPaint:{
            var c=getContext("2d"),cx=width/2,cy=height*.39,r=width*.29
            c.clearRect(0,0,width,height);c.strokeStyle="#171713"
            if(planet.selected||planet.destination){
                c.lineWidth=2.5*planet.unit;c.setLineDash(planet.destination?[4*planet.unit,4*planet.unit]:[])
                c.beginPath();c.arc(cx,cy,r+6*planet.unit,0,Math.PI*2);c.stroke();c.setLineDash([])
            }
            c.lineWidth=1.8*planet.unit;c.fillStyle=planet.faction===0?"#171713":planet.faction===3?"#f0eee5":"#dcdad0"
            c.beginPath();c.arc(cx,cy,r,0,Math.PI*2);c.fill();c.stroke()
            c.save();c.beginPath();c.arc(cx,cy,r-1,0,Math.PI*2);c.clip()
            c.strokeStyle=planet.faction===0?"#77776e":"#aaa79c";c.lineWidth=1.5*planet.unit
            if(planet.variant%2===0){
                for(var y=-2;y<=2;y++){
                    c.beginPath();c.moveTo(cx-r,cy+y*r*.44)
                    c.bezierCurveTo(cx-r*.3,cy+y*r*.44+r*.3,cx+r*.3,cy+y*r*.44-r*.3,cx+r,cy+y*r*.44);c.stroke()
                }
            }else{
                for(var i=0;i<4;i++){
                    var a=(i*2.3+planet.variant)*1.7
                    c.beginPath();c.arc(cx+Math.cos(a)*r*.62,cy+Math.sin(a)*r*.62,r*(.12+i*.025),0,Math.PI*2);c.stroke()
                }
            }
            c.restore()
            // Draw ownership badges rather than depending on symbol fonts.
            var bx=cx+r*.86,by=cy-r*.72,s=5*planet.unit
            c.fillStyle="white";c.strokeStyle="#171713";c.lineWidth=1.8*planet.unit
            c.beginPath();c.arc(bx,by,s+4*planet.unit,0,Math.PI*2);c.fill();c.beginPath()
            if(planet.faction===0)c.arc(bx,by,s,0,Math.PI*2)
            else if(planet.faction===1){c.moveTo(bx,by-s);c.lineTo(bx+s,by+s);c.lineTo(bx-s,by+s);c.closePath()}
            else if(planet.faction===2)c.rect(bx-s,by-s,s*2,s*2)
            else c.arc(bx,by,1.5*planet.unit,0,Math.PI*2)
            c.fillStyle=planet.faction===3?"#171713":"white";c.fill();c.stroke()
        }
    }
    Rectangle {
        anchors.horizontalCenter:parent.horizontalCenter;y:parent.height*.39-height/2
        width:letter.implicitWidth+8*planet.unit;height:letter.implicitHeight
        color:planet.faction===0?"#171713":"#f6f5f0";radius:3*planet.unit
        Text {id:letter;anchors.centerIn:parent;text:planet.label;font.family:"Noto Sans";font.pixelSize:24*planet.unit;font.bold:true;color:planet.faction===0?"white":"#171713"}
    }
    Rectangle {
        anchors.horizontalCenter:parent.horizontalCenter;y:parent.height*.76
        width:count.implicitWidth+6*planet.unit;height:count.implicitHeight;color:"#fbfaf5"
        Text {id:count;anchors.centerIn:parent;text:planet.ships;font.family:"Noto Sans Mono";font.pixelSize:21*planet.unit;font.bold:true;color:"#171713"}
    }
    MouseArea {anchors.fill:parent;onClicked:planet.clicked()}
}
