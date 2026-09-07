// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15
Item {
    id:tile
    property int face:0
    property bool selected:false
    property real unit:1
    property string faceFont:"Noto Serif"
    readonly property real inset:4*unit
    readonly property int number:face<27?face%9+1:face<38?face-33:face-37
    readonly property string marking:face>=18&&face<27?["一","二","三","四","五","六","七","八","九"][face-18]+"\n萬":face>=27?["東","南","西","北","中","發","","梅","蘭","菊","竹","春","夏","秋","冬"][face-27]:""
    Rectangle {anchors.fill:parent;radius:4*tile.unit;color:"#b9b6a9";border.color:"#79766a"}
    Rectangle {id:surface;width:parent.width-tile.inset;height:parent.height-tile.inset;radius:4*tile.unit;color:tile.selected?"#e6e3d7":"#fffdf4";border.color:tile.selected?"#171713":"#767367";border.width:tile.selected?3*tile.unit:1*tile.unit
        Text {visible:tile.marking!=="";anchors.centerIn:parent;text:tile.marking;font.family:tile.faceFont;font.pixelSize:tile.face<27?parent.width*.40:parent.width*.57;font.bold:true;horizontalAlignment:Text.AlignHCenter;lineHeight:1.0;color:"#181812"}
        Rectangle {visible:tile.face===33;anchors.centerIn:parent;width:parent.width*.55;height:parent.height*.57;color:"transparent";border.color:"#171713";border.width:2.5*tile.unit;radius:3*tile.unit}
        Text {visible:tile.face>=34;anchors.top:parent.top;anchors.left:parent.left;anchors.margins:5*tile.unit;text:tile.number;font.family:"Noto Serif";font.pixelSize:parent.width*.19;color:"#171713"}
        Canvas {anchors.fill:parent;anchors.margins:8*tile.unit;visible:tile.face<18||tile.face>=34
            onWidthChanged:requestPaint();onHeightChanged:requestPaint()
            Connections {target:tile;function onFaceChanged(){parent.requestPaint()}}
            onPaint:{
                var c=getContext("2d");c.reset();c.scale(width/100,height/140);c.lineWidth=2.5;c.strokeStyle="#171713";c.fillStyle="#171713"
                if(tile.face>=34){
                    c.beginPath();c.moveTo(20,131);c.bezierCurveTo(50,139,63,117,83,124);c.stroke()
                    for(var leaf=0;leaf<3;leaf++){c.beginPath();c.ellipse(31+leaf*19,120-leaf*3,13,5);c.fill()}return
                }
                if(tile.face===9){
                    c.beginPath();c.ellipse(24,46,43,54);c.stroke();c.beginPath();c.arc(60,41,13,0,2*Math.PI);c.stroke();c.beginPath();c.moveTo(71,37);c.lineTo(89,43);c.lineTo(72,47);c.stroke();c.beginPath();c.moveTo(30,85);c.lineTo(15,119);c.lineTo(51,94);c.stroke();c.beginPath();c.moveTo(46,99);c.lineTo(53,121);c.lineTo(69,121);c.stroke();c.beginPath();c.arc(63,38,2,0,2*Math.PI);c.fill();return
                }
                var n=tile.number,points=[]
                if(n===1)points=[[50,70]]
                else if(n===2)points=[[50,28],[50,112]]
                else if(n===3)points=[[22,25],[50,70],[78,115]]
                else if(n===4)points=[[24,30],[76,30],[24,110],[76,110]]
                else if(n===5)points=[[24,28],[76,28],[50,70],[24,112],[76,112]]
                else if(n===6)points=[[24,24],[76,24],[24,70],[76,70],[24,116],[76,116]]
                else if(n===7)points=[[50,14],[24,45],[76,45],[24,82],[76,82],[24,119],[76,119]]
                else if(n===8)for(var r=0;r<4;r++){points.push([25,17+r*35]);points.push([75,17+r*35])}
                else for(var y=0;y<3;y++)for(var x=0;x<3;x++)points.push([18+x*32,24+y*46])
                for(var i=0;i<points.length;i++){
                    var p=points[i];c.beginPath()
                    if(tile.face<9){c.arc(p[0],p[1],n===1?29:10,0,Math.PI*2);c.stroke();c.beginPath();c.arc(p[0],p[1],n===1?17:4,0,Math.PI*2);if(i%2)c.stroke();else c.fill()}
                    else {c.moveTo(p[0]-3,p[1]-13);c.lineTo(p[0]-3,p[1]+13);c.moveTo(p[0]+3,p[1]-13);c.lineTo(p[0]+3,p[1]+13);for(var node=-9;node<=9;node+=9){c.moveTo(p[0]-6,p[1]+node);c.lineTo(p[0]+6,p[1]+node)}c.stroke()}
                }
            }
        }
    }
}
