// SPDX-License-Identifier: GPL-2.0-or-later
// Original static scene vignettes; no animation or font-dependent symbols.
import QtQuick 2.15
Canvas {
    id:art
    property string scene:"merchant"
    onSceneChanged:requestPaint()
    onWidthChanged:requestPaint()
    onHeightChanged:requestPaint()
    onPaint:{
        var c=getContext("2d");c.reset();var s=Math.min(width/300,height/180);c.translate((width-300*s)/2,(height-180*s)/2);c.scale(s,s)
        c.strokeStyle="#171713";c.fillStyle="#171713";c.lineWidth=3;c.lineJoin="round";c.lineCap="round"
        function line(p,close){c.beginPath();c.moveTo(p[0][0],p[0][1]);for(var i=1;i<p.length;i++)c.lineTo(p[i][0],p[i][1]);if(close)c.closePath();c.stroke()}
        function circle(x,y,r){c.beginPath();c.arc(x,y,r,0,Math.PI*2);c.stroke()}
        if(scene==="merchant"){
            line([[28,160],[28,40],[271,40],[271,160]]);line([[17,41],[40,15],[260,15],[283,41]],true)
            for(var a=0;a<8;a++){line([[47+a*28,16],[37+a*30,41]]);c.beginPath();c.arc(43+a*30,42,15,0,Math.PI);c.stroke()}
            c.strokeRect(14,142,272,19);line([[38,162],[34,175]]);line([[262,162],[267,175]])
            circle(150,105,34);circle(150,105,27);line([[150,79],[140,115],[150,107],[160,95],[150,131]])
            line([[142,78],[158,132]]);line([[127,105],[173,105]]);c.strokeRect(64,88,25,37);line([[67,96],[82,96]]);line([[68,103],[80,103]])
            line([[212,139],[212,100],[232,100],[232,139]]);line([[206,139],[239,139]])
        } else if(scene==="curator"){
            line([[16,162],[284,162]]);line([[18,30],[282,30]]);line([[27,20],[273,20]])
            for(var p=0;p<2;p++){var x=26+p*224;c.strokeRect(x,41,24,105);line([[x-7,38],[x+31,38]]);line([[x-7,150],[x+31,150]]);line([[x+8,47],[x+8,139]]);line([[x+16,47],[x+16,139]])}
            for(var b=0;b<3;b++){var bx=64+b*61;c.strokeRect(bx,126,43,34);line([[bx-4,122],[bx+47,122]])}
            circle(85,99,17);line([[85,87],[85,99],[93,105]])
            line([[128,107],[128,83],[145,79],[145,109],[128,113],[128,107],[145,109],[162,113],[162,83],[145,79]])
            c.beginPath();c.moveTo(186,111);c.quadraticCurveTo(195,104,195,92);c.quadraticCurveTo(206,72,217,92);c.quadraticCurveTo(217,104,226,111);c.closePath();c.stroke();circle(206,115,3)
        } else if(scene==="signal"){
            // A listening station, a distant moon, and a voice on the console.
            c.strokeRect(20,18,260,119);c.strokeRect(28,26,244,103)
            circle(206,65,29);c.beginPath();c.arc(214,58,27,.4,4.4);c.stroke()
            line([[42,118],[87,70],[119,99],[147,82],[184,118]])
            for(var t=0;t<5;t++){var sx=51+t*38,sy=41+(t*17)%39;line([[sx-2,sy],[sx+2,sy]]);line([[sx,sy-2],[sx,sy+2]])}
            line([[9,170],[28,140],[270,140],[291,170]],true)
            line([[55,156],[86,156],[92,150],[100,165],[111,146],[122,163],[129,156],[158,156]])
            circle(237,155,7);line([[183,156],[207,156]])
        } else if(scene==="briar"){
            // Ruined abbey, a curled dragon, and a knight's grounded sword.
            line([[40,167],[40,74],[65,74],[65,49],[90,31],[115,49],[115,74],[139,74],[139,112]])
            c.beginPath();c.moveTo(70,166);c.lineTo(70,105);c.quadraticCurveTo(88,72,107,105);c.lineTo(107,166);c.stroke()
            line([[54,53],[54,30],[64,30]]);line([[126,54],[126,26],[148,26]])
            c.beginPath();c.moveTo(128,162);c.bezierCurveTo(104,147,141,102,177,117);c.bezierCurveTo(180,86,218,102,219,125);c.bezierCurveTo(252,120,267,141,243,156);c.bezierCurveTo(209,178,180,144,209,137);c.stroke()
            line([[159,122],[173,85],[191,116]]);line([[220,124],[229,109],[236,126]])
            line([[224,139],[234,139]]);line([[204,154],[193,161],[185,157]])
            line([[22,110],[22,166],[15,159],[15,110],[22,110]]);line([[8,103],[30,103]]);line([[19,85],[19,102]])
            line([[7,173],[289,173]])
        } else if(scene==="broadcast"){
            // A studio microphone beside the last reel-to-reel recording.
            c.strokeRect(117,40,163,113);circle(157,80,27);circle(240,80,27)
            for(var reel=0;reel<2;reel++){var cx=157+83*reel;circle(cx,80,5);for(var spoke=0;spoke<3;spoke++){var a=spoke*Math.PI*2/3;circle(cx+15*Math.cos(a),80+15*Math.sin(a),5)}}
            line([[156,109],[174,125],[222,125],[241,109]]);c.strokeRect(134,134,41,9);circle(257,137,6)
            c.beginPath();c.moveTo(43,43);c.quadraticCurveTo(66,20,88,43);c.lineTo(88,99);c.quadraticCurveTo(66,123,43,99);c.closePath();c.stroke()
            for(var grille=0;grille<5;grille++)line([[51,49+grille*11],[80,49+grille*11]])
            c.beginPath();c.moveTo(32,87);c.lineTo(32,101);c.quadraticCurveTo(66,140,99,101);c.lineTo(99,87);c.stroke()
            line([[66,124],[66,163]]);line([[39,167],[94,167]]);line([[11,176],[290,176]])
        } else {
            circle(151,86,67);circle(151,86,59);line([[80,164],[222,164]]);line([[60,174],[240,174]])
            c.beginPath();c.arc(151,89,54,0.15,Math.PI-0.15);c.stroke()
            line([[120,95],[160,58],[190,95],[161,85],[120,95]],true);line([[160,58],[161,85],[151,103]])
            line([[21,43],[66,43],[66,142],[21,142]],true);for(var r=0;r<3;r++){c.strokeRect(31,57+r*25,23,12)}
            c.strokeRect(241,43,42,99);circle(262,70,9);line([[251,98],[273,98]]);line([[251,110],[267,110]]);line([[251,122],[273,122]])
            for(var star=0;star<5;star++){var sx=108+star*23,sy=51+(star*31)%62;line([[sx-3,sy],[sx+3,sy]]);line([[sx,sy-3],[sx,sy+3]])}
        }
    }
}
