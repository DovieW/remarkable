// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15
Canvas {
    id:art;property string kind:"gear"
    onKindChanged:requestPaint()
    onWidthChanged:requestPaint()
    onHeightChanged:requestPaint()
    onVisibleChanged:if(visible)requestPaint()
    onPaint:{
        var c=getContext("2d");c.reset();var s=Math.min(width/360,height/240)
        c.translate((width-360*s)/2,(height-240*s)/2);c.scale(s,s)
        var ink="#25271f",paper="#fffef9",wash="#e7e8dc"
        c.lineWidth=4;c.lineCap="round";c.lineJoin="round";c.strokeStyle=ink
        function line(x,y,a,b){c.beginPath();c.moveTo(x,y);c.lineTo(a,b);c.stroke()}
        function poly(points,fill){c.beginPath();c.moveTo(points[0][0],points[0][1]);for(var i=1;i<points.length;i++)c.lineTo(points[i][0],points[i][1]);if(fill){c.closePath();c.fillStyle=fill;c.fill()}c.stroke()}
        function box(x,y,w,h,fill){c.fillStyle=fill||paper;c.fillRect(x,y,w,h);c.strokeRect(x,y,w,h)}
        function circle(x,y,r,fill){c.beginPath();c.arc(x,y,r,0,Math.PI*2);c.fillStyle=fill||paper;c.fill();c.stroke()}
        function gear(x,y,r){circle(x,y,r,paper);circle(x,y,r*.35,paper);for(var i=0;i<12;i++){var a=i*Math.PI/6;line(x+Math.cos(a)*r,y+Math.sin(a)*r,x+Math.cos(a)*(r+12),y+Math.sin(a)*(r+12))}}
        c.beginPath();c.arc(180,120,97,0,Math.PI*2);c.fillStyle=wash;c.fill()
        if(kind==="car"){
            poly([[47,163],[47,132],[94,120],[123,77],[227,77],[265,123],[310,133],[310,163]],paper)
            poly([[106,119],[132,89],[174,89],[174,119]],paper);poly([[188,89],[220,89],[246,119],[188,119]],paper)
            circle(103,163,29,ink);circle(103,163,15,paper);circle(254,163,29,ink);circle(254,163,15,paper);line(44,199,316,199)
        }else if(kind==="airplane"){
            poly([[180,28],[195,103],[307,149],[307,165],[194,142],[190,190],[222,210],[222,221],[180,212],[138,221],[138,210],[170,190],[166,142],[53,165],[53,149],[165,103]],paper)
            line(180,46,180,182)
        }else if(kind==="camera"){
            box(64,81,232,123);box(85,57,70,24);circle(190,143,48,ink);circle(190,143,36,paper);circle(190,143,24,wash);box(83,104,34,22);line(253,101,278,101)
        }else if(kind==="telephone"){
            poly([[98,99],[75,157],[57,188],[65,206],[295,206],[303,188],[285,157],[262,99]],paper)
            c.beginPath();c.moveTo(69,92);c.bezierCurveTo(88,33,271,33,292,92);c.lineTo(264,114);c.lineTo(243,85);c.bezierCurveTo(206,69,150,69,116,85);c.lineTo(96,114);c.closePath();c.fillStyle=ink;c.fill();c.stroke()
            circle(180,153,42);circle(180,153,20);for(var n=0;n<8;n++){var a=n*Math.PI/4;circle(180+Math.cos(a)*31,153+Math.sin(a)*31,4,ink)}
        }else if(kind==="computer"){
            box(91,35,178,129);box(108,51,144,91,wash);line(177,163,177,189);line(142,190,217,190)
            poly([[83,197],[277,197],[297,223],[62,223]],paper);for(var k=0;k<10;k++)line(92+k*18,207,101+k*18,207)
            line(125,75,141,88);line(141,88,125,101);line(157,106,187,106)
        }else if(kind==="refrigerator"){
            box(111,27,140,189);line(111,90,251,90);line(128,49,128,72);line(128,110,128,143)
            line(128,218,128,224);line(234,218,234,224);line(161,60,203,60);line(182,40,182,80);line(168,46,196,74);line(168,74,196,46)
        }else if(kind==="light"){
            c.beginPath();c.moveTo(153,158);c.bezierCurveTo(147,133,121,116,121,85);c.bezierCurveTo(121,8,239,8,239,85);c.bezierCurveTo(239,116,213,133,207,158);c.closePath();c.fillStyle=paper;c.fill();c.stroke()
            box(153,158,54,37);line(156,168,204,168);line(156,183,204,183);poly([[163,196],[169,207],[190,207],[198,196]],ink)
            poly([[168,156],[159,103],[179,118],[201,103],[192,156]])
            for(var a=0;a<5;a++){var t=Math.PI+a*Math.PI/4;line(180+Math.cos(t)*83,86+Math.sin(t)*83,180+Math.cos(t)*98,86+Math.sin(t)*98)}
        }else if(kind==="press"){
            box(80,40,22,174);box(259,40,22,174);box(66,39,228,22);line(180,61,180,141)
            for(var y=71;y<125;y+=10)line(171,y,189,y-6)
            box(122,139,115,18);box(104,177,151,17);poly([[123,173],[229,173],[245,204],[138,204]],paper)
            line(178,112,258,93);circle(263,92,5,ink)
        }else if(kind==="wheel"){
            circle(180,120,79);circle(180,120,65);circle(180,120,13,ink)
            for(var i=0;i<10;i++){var a=i*Math.PI/5;line(180+Math.cos(a)*13,120+Math.sin(a)*13,180+Math.cos(a)*64,120+Math.sin(a)*64)}
        }else if(kind==="battery"){
            box(90,70,176,105);box(126,56,27,14);box(213,56,27,14);line(115,103,147,103);line(131,87,131,119);line(217,103,244,103)
            poly([[180,103],[161,139],[184,139],[176,166],[201,126],[179,126]],ink)
        }else if(kind==="magnet"){
            c.beginPath();c.moveTo(106,57);c.lineTo(106,144);c.bezierCurveTo(106,233,254,233,254,144);c.lineTo(254,57);c.lineTo(211,57);c.lineTo(211,144);c.bezierCurveTo(211,178,149,178,149,144);c.lineTo(149,57);c.closePath();c.fillStyle=paper;c.fill();c.stroke();line(106,94,149,94);line(211,94,254,94)
        }else if(kind==="metal"){
            poly([[94,146],[130,91],[238,91],[267,146]],paper);poly([[94,146],[94,170],[267,170],[267,146]],paper);line(144,110,219,110)
        }else if(kind==="drop"){
            c.beginPath();c.moveTo(180,28);c.bezierCurveTo(152,79,102,123,132,175);c.bezierCurveTo(158,220,237,194,235,149);c.bezierCurveTo(234,110,200,65,180,28);c.fillStyle=paper;c.fill();c.stroke();c.beginPath();c.moveTo(148,135);c.quadraticCurveTo(138,163,162,174);c.stroke()
        }else if(kind==="tool"){
            poly([[116,35],[109,77],[137,93],[163,76],[156,34],[179,57],[180,94],[163,116],[223,182],[204,201],[145,133],[119,127],[94,102],[92,66]],paper);circle(210,184,5,ink)
        }else if(kind==="engine"){
            box(103,69,144,103);box(124,43,40,26);box(99,172,151,19);line(247,93,278,93);line(278,93,278,141);line(247,141,278,141);circle(173,120,31);line(151,142,193,98)
        }else if(kind==="book"){
            poly([[180,65],[81,47],[81,187],[180,204],[279,187],[279,47]],paper);line(180,66,180,204);for(var y=88;y<170;y+=24){line(101,y,159,y+9);line(203,y+9,258,y)}
        }else{gear(155,136,54);gear(244,67,28);line(240,168,294,168);line(294,168,282,156);line(294,168,282,180)}
    }
}
