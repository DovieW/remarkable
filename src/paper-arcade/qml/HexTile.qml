// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15
Canvas {
    id:tile
    property var edges:[-1,-1,-1,-1,-1,-1]
    property bool selected:false
    property bool allowed:false
    property real unit:1
    onEdgesChanged:requestPaint()
    onSelectedChanged:requestPaint()
    onAllowedChanged:requestPaint()
    onWidthChanged:requestPaint()
    onHeightChanged:requestPaint()
    onPaint:{
        var c=getContext("2d");c.clearRect(0,0,width,height)
        var r=Math.min(height/2-2*unit,width/Math.sqrt(3)-2*unit),cx=width/2,cy=height/2,present=edges[0]>=0
        function point(angle){return [cx+r*Math.cos(angle),cy+r*Math.sin(angle)]}
        if(!present&&!allowed&&!selected){c.fillStyle="#d7d8ca";c.fillRect(cx-unit,cy-unit,2*unit,2*unit);return}
        var shades=["#bdc5ad","#e1d8c5","#f4efdf","#d1dbd6"]
        for(var s=0;s<6;s++){
            var a=point((s*60-30)*Math.PI/180),b=point((s*60+30)*Math.PI/180),t=edges[s]
            c.beginPath();c.moveTo(cx,cy);c.lineTo(a[0],a[1]);c.lineTo(b[0],b[1]);c.closePath();c.fillStyle=present?shades[t]:"#faf9f0";c.fill()
            if(!present)continue
            var x=cx+Math.cos(s*Math.PI/3)*r*.59,y=cy+Math.sin(s*Math.PI/3)*r*.59,k=r*.14
            c.strokeStyle="#3e4c32";c.fillStyle="#4b6038";c.lineWidth=Math.max(1.3*unit,1)
            if(t===0){c.beginPath();c.moveTo(x,y-k);c.lineTo(x+k*.7,y+k*.55);c.lineTo(x-k*.7,y+k*.55);c.closePath();c.fill();c.beginPath();c.moveTo(x,y+k*.5);c.lineTo(x,y+k);c.stroke()}
            else if(t===1){c.fillStyle="#8a8069";c.fillRect(x-k*.6,y-k*.1,k*1.2,k);c.beginPath();c.moveTo(x-k,y-k*.1);c.lineTo(x,y-k);c.lineTo(x+k,y-k*.1);c.stroke()}
            else if(t===2){for(var j=-1;j<=1;j++){c.beginPath();c.moveTo(x-k,y+j*k*.65);c.lineTo(x+k,y+j*k*.65);c.stroke()}}
            else {for(var w=0;w<2;w++){c.beginPath();c.moveTo(x-k,y+w*k);c.quadraticCurveTo(x,y-k*.6+w*k,x+k,y+w*k);c.stroke()}}
        }
        c.beginPath();for(var v=0;v<6;v++){var p=point((v*60-30)*Math.PI/180);v?c.lineTo(p[0],p[1]):c.moveTo(p[0],p[1])}c.closePath();c.strokeStyle=selected?"#26371c":present?"#687956":"#929e81";c.lineWidth=(selected?3.5:1.3)*unit;c.stroke()
    }
}
