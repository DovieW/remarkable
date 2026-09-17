// SPDX-License-Identifier: GPL-2.0-or-later
// Original, font-independent line art. Unknown discoveries get stable specimens.
import QtQuick 2.15
Canvas {
    id:icon
    property string name:""
    property string kind:""
    property color ink:"#171713"
    onNameChanged:requestPaint()
    onKindChanged:requestPaint()
    onInkChanged:requestPaint()
    onWidthChanged:requestPaint()
    onHeightChanged:requestPaint()
    onPaint:{
        var c=getContext("2d");c.reset();c.scale(width/80,height/80)
        c.strokeStyle=ink;c.fillStyle=ink;c.lineWidth=3;c.lineCap="round";c.lineJoin="round"
        function line(points,close){c.beginPath();c.moveTo(points[0][0],points[0][1]);for(var i=1;i<points.length;i++)c.lineTo(points[i][0],points[i][1]);if(close)c.closePath();c.stroke()}
        function circle(x,y,r,fill){c.beginPath();c.arc(x,y,r,0,Math.PI*2);if(fill)c.fill();else c.stroke()}
        function wave(y){c.beginPath();c.moveTo(12,y);c.bezierCurveTo(24,y-14,32,y+14,44,y);c.bezierCurveTo(54,y-12,60,y+8,69,y-2);c.stroke()}
        function stem(x,y){line([[x,y],[x,y-35]]);c.beginPath();c.moveTo(x,y-13);c.quadraticCurveTo(x-26,y-32,x-16,y-32);c.quadraticCurveTo(x,y-34,x,y-13);c.moveTo(x,y-22);c.quadraticCurveTo(x+24,y-41,x+20,y-26);c.quadraticCurveTo(x+12,y-18,x,y-22);c.stroke()}
        function roof(){line([[12,37],[40,13],[68,37]]);line([[20,31],[20,68],[60,68],[60,31]])}
        function cloud(){c.beginPath();c.moveTo(23,54);c.bezierCurveTo(3,54,8,30,27,34);c.bezierCurveTo(24,8,60,11,59,34);c.bezierCurveTo(77,32,76,54,58,54);c.closePath();c.stroke()}
        var n=name.toLowerCase()
        var originals=["air","water","fire","earth","lava","energy","steam","mist","mud","dust","sand","stone","charcoal","metal","glass","clay","brick","plant","garden","tree","algae","axe","lumber","clock","wire","lamp","house","greenhouse","farm","engine","train","rainbow","cloud","storm"]
        if(kind&&originals.indexOf(n)<0)n=kind
        if(n==="air"){wave(25);wave(42);wave(59)}
        else if(n==="water"){c.beginPath();c.moveTo(40,9);c.bezierCurveTo(32,28,14,39,18,53);c.bezierCurveTo(25,77,64,70,62,50);c.bezierCurveTo(62,37,46,23,40,9);c.closePath();c.stroke();line([[28,50],[31,59],[37,62]])}
        else if(n==="fire"){c.beginPath();c.moveTo(40,8);c.bezierCurveTo(45,30,66,34,63,53);c.bezierCurveTo(59,78,16,72,17,50);c.quadraticCurveTo(17,37,27,30);c.quadraticCurveTo(24,45,34,44);c.quadraticCurveTo(49,39,40,8);c.stroke();line([[35,64],[39,50],[47,63]])}
        else if(n==="earth"||n==="lava"){line([[7,64],[32,17],[50,45],[61,30],[74,64]],true);line([[22,37],[32,43],[39,30]]);if(n==="lava")line([[34,44],[30,55],[39,59],[35,67]])}
        else if(n==="energy"){line([[46,7],[17,46],[38,46],[29,73],[65,32],[44,32]],true)}
        else if(n==="steam"||n==="mist"){wave(62);for(var k=0;k<3;k++){c.beginPath();c.moveTo(21+k*19,48);c.bezierCurveTo(5+k*19,33,34+k*19,29,21+k*19,13);c.stroke()}if(n==="mist")wave(72)}
        else if(n==="mud"){c.beginPath();c.moveTo(11,48);c.bezierCurveTo(11,25,69,25,69,48);c.bezierCurveTo(69,71,11,71,11,48);c.stroke();line([[21,46],[33,50],[43,43],[58,48]]);circle(30,27,3,true);circle(49,22,4,true)}
        else if(n==="dust"||n==="sand"){if(n==="sand")line([[9,65],[38,22],[72,65]],true);for(var d=0;d<9;d++)circle(19+(d*17)%44,26+(d*13)%34,1.6+(d%2),true)}
        else if(n==="stone"||n==="charcoal"){line([[12,45],[28,15],[57,20],[71,54],[51,68],[24,66]],true);line([[28,15],[35,45],[71,54]]);line([[35,45],[24,66]]);if(n==="charcoal")for(var h=0;h<4;h++)line([[21+h*6,36],[24+h*6,54]])}
        else if(n==="metal"){line([[12,57],[24,28],[60,28],[71,57]],true);line([[12,57],[12,65],[71,65],[71,57]]);line([[30,36],[49,36]])}
        else if(n==="glass"){line([[20,13],[25,42],[40,49],[55,42],[60,13]],true);line([[40,49],[40,69]]);line([[25,69],[55,69]]);line([[28,23],[31,36]])}
        else if(n==="clay"){c.beginPath();c.moveTo(25,16);c.lineTo(55,16);c.bezierCurveTo(45,27,73,46,60,65);c.lineTo(20,65);c.bezierCurveTo(7,46,35,27,25,16);c.stroke();line([[23,52],[57,52]])}
        else if(n==="brick"){c.strokeRect(10,21,60,40);line([[10,41],[70,41]]);line([[40,21],[40,41]]);line([[25,41],[25,61]]);line([[55,41],[55,61]])}
        else if(n==="plant"||n==="garden"){stem(40,68);if(n==="garden"){line([[8,69],[72,69]]);circle(14,55,5);circle(64,55,5)}}
        else if(n==="tree"){line([[40,68],[40,27]]);line([[40,51],[27,41]]);line([[40,39],[51,29]]);c.beginPath();c.moveTo(21,48);c.bezierCurveTo(-3,31,25,9,38,16);c.bezierCurveTo(53,0,84,34,61,48);c.stroke();line([[28,68],[52,68]])}
        else if(n==="algae"){for(var a=0;a<3;a++){c.beginPath();c.moveTo(21+a*19,67);c.bezierCurveTo(43+a*19,46,2+a*19,39,23+a*19,13);c.stroke()}line([[10,69],[70,69]])}
        else if(n==="axe"){line([[26,69],[48,17]]);line([[35,29],[27,19],[12,36],[31,43]],true);line([[43,17],[51,20],[29,72]])}
        else if(n==="lumber"){line([[17,26],[55,14],[69,52],[31,66]],true);circle(24,47,17);circle(24,47,8);line([[39,30],[60,23]])}
        else if(n==="clock"){circle(40,40,29);circle(40,40,3,true);line([[40,20],[40,40],[54,47]]);for(var t=0;t<4;t++){var angle=t*Math.PI/2;line([[40+23*Math.cos(angle),40+23*Math.sin(angle)],[40+26*Math.cos(angle),40+26*Math.sin(angle)]])}}
        else if(n==="wire"){circle(15,57,6);circle(66,23,6);c.beginPath();c.moveTo(21,57);c.bezierCurveTo(91,70,-15,13,59,23);c.stroke()}
        else if(n==="lamp"){line([[27,15],[53,15],[66,46],[14,46]],true);line([[40,46],[40,67]]);line([[23,68],[57,68]]);line([[55,47],[55,57]])}
        else if(n==="house"||n==="greenhouse"||n==="farm"){roof();if(n==="greenhouse"){line([[40,15],[40,68]]);line([[20,43],[60,43]]);line([[30,26],[30,68]]);line([[50,26],[50,68]])}else{line([[31,68],[31,43],[48,43],[48,68]]);if(n==="farm"){line([[31,43],[48,68]]);line([[48,43],[31,68]])}else c.strokeRect(27,29,9,8)}}
        else if(n==="engine"||n==="train"){line([[12,57],[12,35],[39,35],[39,18],[62,18],[62,57]],true);line([[20,34],[20,21],[29,21],[29,34]]);c.strokeRect(46,25,9,12);circle(23,61,8);circle(51,61,8);line([[5,72],[73,72]]);if(n==="train")line([[62,46],[73,46],[73,60],[62,60]])}
        else if(n==="rainbow"){for(var r=0;r<3;r++){c.beginPath();c.arc(40,62,31-r*10,Math.PI,Math.PI*2);c.stroke()}line([[7,65],[24,65]]);line([[56,65],[73,65]])}
        else if(n==="cloud"||n==="storm"){cloud();if(n==="storm")line([[42,56],[32,66],[43,66],[36,76]])}
        else if(n==="wind"){wave(23);wave(40);c.beginPath();c.moveTo(12,58);c.lineTo(48,58);c.bezierCurveTo(76,58,76,34,60,36);c.stroke()}
        else if(n==="dna"){for(var h=0;h<2;h++){c.beginPath();c.moveTo(h?57:23,9);c.bezierCurveTo(h?3:77,28,h?77:3,52,h?23:57,71);c.stroke()}for(var d=0;d<6;d++){var y=15+d*10,x=12*Math.cos(d*Math.PI/3);line([[40-x,y],[40+x,y]])}}
        else if(n==="cell"){circle(40,40,28);circle(43,38,9);circle(24,32,3,true);circle(49,57,3,true);line([[23,49],[29,54],[33,49]]);line([[52,23],[58,29]])}
        else if(n==="planet"){circle(40,40,22);c.save();c.translate(40,40);c.rotate(-0.45);c.beginPath();c.moveTo(-36,0);c.bezierCurveTo(-36,-14,36,-14,36,0);c.bezierCurveTo(36,14,-36,14,-36,0);c.stroke();c.restore();circle(59,15,3,true)}
        else if(n==="crystal"){line([[25,15],[48,8],[65,34],[53,68],[27,72],[12,44]],true);line([[25,15],[33,40],[48,8]]);line([[33,40],[65,34]]);line([[33,40],[27,72]]);line([[33,40],[53,68]])}
        else if(n==="book"){line([[40,20],[25,13],[9,17],[9,63],[25,60],[40,67],[55,60],[71,63],[71,17],[55,13],[40,20],[40,67]]);line([[17,29],[30,30]]);line([[17,40],[30,41]]);line([[50,30],[63,29]]);line([[50,41],[63,40]])}
        else if(n==="food"){c.beginPath();c.moveTo(14,55);c.bezierCurveTo(5,12,76,12,67,55);c.closePath();c.stroke();line([[14,55],[17,66],[64,66],[67,55]]);for(var f=0;f<3;f++)line([[28+f*10,31],[23+f*10,41]])}
        else if(n==="fish"){c.beginPath();c.moveTo(12,40);c.quadraticCurveTo(35,9,58,40);c.quadraticCurveTo(35,71,12,40);c.stroke();line([[58,40],[73,25],[73,55],[58,40]]);circle(26,37,3,true);line([[38,23],[43,13],[50,30]])}
        else if(n==="bird"){c.beginPath();c.moveTo(11,47);c.quadraticCurveTo(31,27,43,43);c.quadraticCurveTo(49,9,62,20);c.quadraticCurveTo(69,39,55,53);c.quadraticCurveTo(32,73,11,47);c.stroke();line([[63,23],[75,29],[64,32]]);circle(58,24,2,true);line([[36,57],[36,70]]);line([[48,56],[48,70]])}
        else if(n==="tool"){line([[19,67],[49,35],[60,36],[71,23],[62,10],[58,24],[48,24],[47,10],[36,21],[39,32],[9,59]],true);circle(18,59,3)}
        else if(n==="snow"){for(var s=0;s<6;s++){var an=s*Math.PI/3;c.save();c.translate(40,40);c.rotate(an);line([[0,0],[0,-32]]);line([[-8,-22],[0,-15],[8,-22]]);c.restore()}}
        else if(n==="sun"){circle(40,40,18);for(var s=0;s<8;s++){var an=s*Math.PI/4;line([[40+25*Math.cos(an),40+25*Math.sin(an)],[40+34*Math.cos(an),40+34*Math.sin(an)]])}}
        else if(n==="moon"){c.beginPath();c.moveTo(52,10);c.bezierCurveTo(7,2,1,67,46,70);c.quadraticCurveTo(65,69,71,53);c.bezierCurveTo(35,67,21,24,52,10);c.stroke()}
        else if(n==="boat"){line([[10,51],[70,51],[58,67],[22,67]],true);line([[40,51],[40,10],[66,44],[40,44]]);line([[34,20],[15,44],[34,44]],true);wave(74)}
        else if(n==="music"){line([[28,58],[28,17],[62,10],[62,51]]);line([[28,28],[62,21]]);circle(19,60,9,true);circle(53,53,9,true)}
        else if(n==="mushroom"){c.beginPath();c.moveTo(8,43);c.bezierCurveTo(9,0,71,0,72,43);c.closePath();c.stroke();line([[31,44],[27,71],[53,71],[49,44]]);circle(28,28,4);circle(49,22,4);circle(58,36,3)}
        else if(name.length){
            var hash=0;for(var j=0;j<name.length;j++)hash=(hash*31+name.charCodeAt(j))>>>0
            var petals=4+hash%4,pts=[];for(var p=0;p<petals*2;p++){var theta=p*Math.PI/petals-Math.PI/2,rr=p%2?18:31;pts.push([40+Math.cos(theta)*rr,40+Math.sin(theta)*rr])}
            line(pts,true);circle(40,40,8+(hash%5));if(hash%2)line([[40,33],[40,47]])
        }
    }
}
