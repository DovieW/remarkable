// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15
Canvas {
    id:art
    property string kind:"player"
    property bool dark:false
    onKindChanged:requestPaint()
    onDarkChanged:requestPaint()
    onWidthChanged:requestPaint()
    onHeightChanged:requestPaint()
    onPaint:{
        var c=getContext("2d");c.clearRect(0,0,width,height);c.save();c.scale(width/100,height/100)
        c.strokeStyle=dark?"#fffdf4":"#25261f";c.fillStyle=dark?"#fffdf4":"#25261f";c.lineWidth=4;c.lineJoin="round";c.lineCap="round"
        function line(points,fill){c.beginPath();for(var i=0;i<points.length;i++)i?c.lineTo(points[i][0],points[i][1]):c.moveTo(points[i][0],points[i][1]);if(fill){c.closePath();c.fill()}else c.stroke()}
        function circle(x,y,r,fill){c.beginPath();c.arc(x,y,r,0,Math.PI*2);fill?c.fill():c.stroke()}
        if(kind==="player"){
            line([[24,83],[31,42],[50,23],[69,42],[76,83]],true);circle(50,35,12,true);c.fillStyle=dark?"#25261f":"#fffdf4";line([[38,40],[50,45],[62,40],[57,55],[43,55]],true);c.fillStyle=c.strokeStyle;line([[78,27],[78,76]],false);line([[70,42],[87,42]],false);line([[35,84],[32,92]],false);line([[66,84],[70,92]],false)
        }else if(kind.indexOf("mech")===0){
            c.strokeRect(31,30,40,38);c.fillRect(41,19,20,13);line([[36,69],[29,85],[15,85]],false);line([[65,69],[74,85],[86,85]],false);circle(50,45,7,false)
            if(kind==="mech0"){c.fillRect(11,37,16,24);c.fillRect(76,37,16,24)}
            else if(kind==="mech1"){c.fillRect(76,20,9,43);line([[69,50],[82,50]],false);line([[23,48],[30,48]],false)}
            else {line([[69,45],[86,35],[87,60],[76,64]],false);line([[31,46],[17,55],[17,68]],false)}
        }else if(kind.indexOf("enemy")===0){
            var type=Number(kind.substring(5));line([[20,67],[31,40],[50,31],[71,40],[82,67],[65,80],[36,80]],true)
            if(type===1||type===5){line([[78,27],[89,49],[79,74]],false);line([[77,51],[98,51]],false)}
            if(type===2||type===6){line([[27,42],[15,17],[42,34]],true);line([[60,34],[85,17],[73,44]],true)}
            if(type===3)c.strokeRect(7,48,28,37)
            if(type===4){line([[29,52],[4,34],[17,76]],false);line([[71,52],[96,34],[82,76]],false)}
            c.fillStyle=dark?"#25261f":"#fffdf4";line([[36,48],[45,53],[36,56]],true);line([[64,48],[54,53],[64,56]],true);line([[40,65],[50,71],[62,64]],true)
        }else if(kind==="city"||kind==="shop"){
            line([[12,45],[30,27],[48,45]],false);c.strokeRect(17,45,26,34);line([[45,35],[66,13],[88,35]],false);c.strokeRect(52,35,28,44);c.fillRect(60,58,10,21);c.strokeRect(23,53,9,11);if(kind==="shop")line([[9,84],[89,84]],false)
        }else if(kind==="rock"){
            line([[13,73],[24,35],[48,18],[81,41],[89,76]],true);c.strokeStyle=dark?"#25261f":"#fffdf4";line([[46,29],[34,47],[53,64]],false);line([[53,41],[74,50]],false)
        }else if(kind==="water"){
            for(var j=0;j<3;j++){c.beginPath();c.moveTo(12,30+j*20);c.bezierCurveTo(30,12+j*20,60,48+j*20,88,30+j*20);c.stroke()}
        }else if(kind==="stairs"){
            line([[18,22],[41,22],[41,42],[61,42],[61,62],[81,62],[81,82]],false);line([[20,85],[54,85]],false);line([[31,75],[20,85],[31,95]],false)
        }else if(kind==="rest"){
            line([[19,85],[50,18],[81,85]],false);line([[35,85],[50,48],[65,85]],false);line([[12,87],[89,87]],false)
        }else if(kind==="chest"){
            c.strokeRect(15,39,70,44);line([[15,39],[24,24],[76,24],[85,39]],false);line([[16,53],[85,53]],false);c.fillRect(44,45,12,20)
        }
        c.restore()
    }
}
