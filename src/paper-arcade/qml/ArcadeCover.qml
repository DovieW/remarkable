// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15

// Original, resolution-independent ink illustrations. No font symbols, images,
// animation, randomness, or network requests are needed to render the shelf.
Canvas {
    id:cover
    property string gameId:""
    TechOriginsArt {anchors.fill:parent;visible:cover.gameId==="tech-origins";kind:"origins"}
    onGameIdChanged:requestPaint()
    onWidthChanged:requestPaint()
    onHeightChanged:requestPaint()
    onVisibleChanged:if(visible)requestPaint()
    onPaint:{
        var c=getContext("2d")
        c.reset()
        var scale=Math.min(width/360,height/260)
        c.translate((width-360*scale)/2,(height-260*scale)/2)
        c.scale(scale,scale)
        var ink="#25271f",paper="#fffef9",wash="#e7e8dc",muted="#a4a899"
        c.lineWidth=3;c.lineCap="round";c.lineJoin="round"
        function path(points,fill,close){
            c.beginPath();c.moveTo(points[0][0],points[0][1])
            for(var i=1;i<points.length;i++)c.lineTo(points[i][0],points[i][1])
            if(close)c.closePath()
            if(fill){c.fillStyle=fill;c.fill()}
            c.strokeStyle=ink;c.stroke()
        }
        function line(x,y,x2,y2,color){c.beginPath();c.moveTo(x,y);c.lineTo(x2,y2);c.strokeStyle=color||ink;c.stroke()}
        function disc(x,y,r,fill,stroke){c.beginPath();c.arc(x,y,r,0,Math.PI*2);c.fillStyle=fill;c.fill();if(stroke){c.strokeStyle=stroke;c.stroke()}}
        function box(x,y,w,h,r,fill,stroke){
            c.beginPath();c.moveTo(x+r,y);c.lineTo(x+w-r,y);c.quadraticCurveTo(x+w,y,x+w,y+r)
            c.lineTo(x+w,y+h-r);c.quadraticCurveTo(x+w,y+h,x+w-r,y+h);c.lineTo(x+r,y+h)
            c.quadraticCurveTo(x,y+h,x,y+h-r);c.lineTo(x,y+r);c.quadraticCurveTo(x,y,x+r,y)
            c.closePath();c.fillStyle=fill;c.fill();if(stroke){c.strokeStyle=stroke;c.stroke()}
        }
        function star(x,y,r){path([[x,y-r],[x+r*.28,y-r*.28],[x+r,y],[x+r*.28,y+r*.28],[x,y+r],[x-r*.28,y+r*.28],[x-r,y],[x-r*.28,y-r*.28]],ink,true)}
        function ellipse(x,y,rx,ry,angle,start,end){
            c.save();c.translate(x,y);c.rotate(angle);c.scale(1,ry/rx)
            c.beginPath();c.arc(0,0,rx,start,end);c.strokeStyle=ink;c.stroke();c.restore()
        }
        function hex(x,y,r,fill){var p=[];for(var i=0;i<6;i++){var a=Math.PI/3*i;p.push([x+Math.cos(a)*r,y+Math.sin(a)*r])}path(p,fill,true)}
        function spade(x,y,s){
            c.save();c.translate(x,y);c.scale(s,s);c.beginPath();c.moveTo(0,-36)
            c.bezierCurveTo(-13,-19,-40,-3,-26,15);c.bezierCurveTo(-16,26,-4,18,0,10)
            c.bezierCurveTo(4,18,16,26,26,15);c.bezierCurveTo(40,-3,13,-19,0,-36)
            c.closePath();c.fillStyle=ink;c.fill();path([[-7,16],[-13,31],[13,31],[7,16]],ink,true);c.restore()
        }
        function die(x,y,size,angle,value){
            c.save();c.translate(x,y);c.rotate(angle);box(4,6,size,size,12,muted,ink);box(0,0,size,size,12,paper,ink)
            var p=value===1?[[.5,.5]]:value===3?[[.25,.25],[.5,.5],[.75,.75]]:[[.25,.25],[.75,.25],[.5,.5],[.25,.75],[.75,.75]]
            for(var i=0;i<p.length;i++)disc(p[i][0]*size,p[i][1]*size,size*.065,ink)
            c.restore()
        }
        if(gameId==="conquest"){
            disc(180,130,101,wash)
            ellipse(175,133,144,37,-.36,Math.PI,Math.PI*2)
            disc(175,130,64,paper,ink)
            c.beginPath();c.moveTo(119,100);c.bezierCurveTo(146,110,176,89,215,80);c.strokeStyle=muted;c.stroke()
            c.beginPath();c.moveTo(116,139);c.bezierCurveTo(162,145,195,107,236,116);c.stroke()
            c.beginPath();c.moveTo(135,174);c.bezierCurveTo(171,172,201,142,237,150);c.stroke()
            ellipse(175,133,144,37,-.36,0,Math.PI)
            disc(280,55,17,ink);disc(286,50,5,paper)
            star(74,53,9);star(285,207,8);disc(54,168,3,ink);disc(227,30,3,ink)
            path([[287,118],[313,103],[305,131],[301,119]],paper,true)
        } else if(gameId==="alchemy"){
            disc(180,137,96,wash)
            box(67,180,226,29,5,paper,ink);line(84,191,278,191,muted)
            c.beginPath();c.moveTo(158,60);c.lineTo(158,111);c.bezierCurveTo(98,151,118,188,180,188)
            c.bezierCurveTo(242,188,262,151,202,111);c.lineTo(202,60);c.closePath();c.fillStyle=paper;c.fill();c.strokeStyle=ink;c.stroke()
            c.beginPath();c.moveTo(134,147);c.bezierCurveTo(158,129,183,159,225,143);c.bezierCurveTo(243,171,218,180,180,180)
            c.bezierCurveTo(147,180,128,168,134,147);c.fillStyle=ink;c.fill()
            disc(164,158,5,paper);disc(195,167,3,paper);box(152,53,56,13,3,paper,ink)
            disc(181,33,7,paper,ink);disc(217,22,3,ink);star(265,95,16);star(91,110,10)
            path([[70,174],[79,145],[100,157],[94,180]],paper,true)
            path([[257,178],[251,154],[272,140],[284,169],[277,181]],paper,true);line(272,140,268,176)
        } else if(gameId==="outwit"){
            disc(180,134,97,wash)
            for(var side=0;side<2;side++){
                c.save();if(side){c.translate(360,0);c.scale(-1,1)}
                c.beginPath();c.moveTo(70,216);c.bezierCurveTo(74,187,108,195,112,168);c.lineTo(112,157)
                c.bezierCurveTo(99,153,90,143,90,122);c.bezierCurveTo(83,85,124,76,143,93)
                c.bezierCurveTo(154,104,151,116,163,129);c.lineTo(150,135);c.lineTo(149,153)
                c.quadraticCurveTo(150,166,132,165);c.lineTo(132,180);c.quadraticCurveTo(172,188,174,216)
                c.closePath();c.fillStyle=side?ink:paper;c.fill();c.strokeStyle=ink;c.stroke()
                line(135,117,140,117,side?paper:ink);c.restore()
            }
            box(95,28,87,43,13,paper,ink);path([[122,71],[122,82],[139,71]],paper,false)
            box(194,49,71,36,11,ink,ink);path([[233,85],[245,94],[245,82]],ink,false)
            disc(119,49,3,ink);disc(138,49,3,ink);disc(157,49,3,ink)
            line(211,65,246,65,paper);star(180,147,10)
        } else if(gameId==="hollowkeep"){
            disc(181,121,94,wash);disc(241,64,25,paper,ink)
            path([[81,209],[81,85],[112,59],[143,85],[143,115],[214,115],[214,85],[245,59],[276,85],[276,209]],paper,true)
            path([[72,87],[112,49],[152,87]],ink,true);path([[205,87],[245,49],[285,87]],ink,true)
            path([[138,116],[138,100],[153,100],[153,116],[173,116],[173,100],[188,100],[188,116],[207,116],[207,100],[221,100],[221,126]],paper,false)
            c.beginPath();c.moveTo(151,210);c.lineTo(151,166);c.bezierCurveTo(151,128,207,128,207,166);c.lineTo(207,210);c.closePath();c.fillStyle=ink;c.fill()
            disc(179,170,7,paper);box(176,170,6,19,1,paper)
            box(106,104,10,27,5,ink);box(240,104,10,27,5,ink)
            line(92,153,115,153,muted);line(246,176,269,176,muted);line(118,188,136,188,muted)
            line(70,211,289,211);line(115,226,244,226);line(145,239,214,239);star(61,44,7)
        } else if(gameId==="ironbound"){
            disc(180,123,97,wash)
            path([[76,213],[125,188],[244,189],[285,213],[238,236],[122,236]],paper,true)
            c.save();c.lineWidth=1.5;line(104,214,261,214,muted);line(145,197,140,231,muted);line(216,197,231,231,muted);c.restore()
            path([[130,156],[160,157],[161,203],[145,220],[114,220],[114,206],[132,199]],ink,true)
            path([[199,157],[229,156],[227,199],[245,206],[245,220],[213,220],[198,203]],ink,true)
            path([[130,90],[148,73],[211,73],[230,90],[224,152],[206,170],[154,170],[135,152]],paper,true)
            box(157,87,46,19,4,ink);line(165,96,195,96,paper)
            path([[157,121],[202,121],[196,147],[164,147]],wash,true);disc(180,135,6,ink)
            path([[128,95],[104,96],[90,135],[111,153],[130,132]],ink,true)
            path([[231,95],[255,96],[269,135],[248,153],[229,132]],ink,true)
            box(143,40,74,28,6,ink);box(151,48,58,11,2,paper);line(179,40,179,24)
            path([[53,148],[65,136],[77,148]],null,false);line(65,136,65,181);star(286,62,10)
        } else if(gameId==="hearthlands"){
            disc(181,134,97,wash)
            hex(121,146,65,paper);hex(232,146,65,paper);hex(177,50,47,paper)
            path([[144,69],[164,33],[180,54],[192,37],[211,69]],wash,true)
            path([[155,49],[164,33],[173,48],[167,46],[162,50]],paper,true)
            path([[90,164],[90,125],[121,105],[151,125],[151,164]],paper,true)
            path([[81,129],[121,97],[160,129],[153,135],[121,111],[88,135]],ink,true)
            box(116,141,12,23,1,ink);box(97,135,9,11,1,wash,ink)
            for(var t=0;t<3;t++){var tx=205+t*25,ty=134+(t===1?-20:8);line(tx,ty+22,tx,ty+35);path([[tx,ty-25],[tx-17,ty+6],[tx-10,ty+6],[tx-21,ty+23],[tx+21,ty+23],[tx+10,ty+6],[tx+17,ty+6]],ink,true)}
            c.beginPath();c.moveTo(101,197);c.bezierCurveTo(146,181,151,213,181,206);c.bezierCurveTo(211,198,224,214,258,204);c.strokeStyle=ink;c.stroke()
            c.beginPath();c.moveTo(111,210);c.bezierCurveTo(146,200,152,226,182,219);c.bezierCurveTo(209,213,226,227,249,218);c.strokeStyle=muted;c.stroke()
            star(71,59,8);disc(285,78,4,ink)
        } else if(gameId==="solitaire"){
            disc(180,136,96,wash)
            for(var card=0;card<3;card++){
                c.save();c.translate(181,148);c.rotate((card-1)*.25);c.translate(-52+(card-1)*38,-88)
                box(4,5,107,150,9,muted,ink);box(0,0,107,150,9,paper,ink)
                if(card===2){spade(53,81,1);c.fillStyle=ink;c.font="bold 23px serif";c.fillText("A",10,27);c.save();c.translate(98,124);c.rotate(Math.PI);c.fillText("A",0,0);c.restore()}
                else {path([[20,13],[28,24],[20,35],[12,24]],card===0?paper:ink,true);path([[53,48],[73,77],[53,106],[33,77]],paper,true)}
                c.restore()
            }
            star(66,59,10);star(293,188,9)
        } else if(gameId==="mahjong"){
            disc(180,130,96,wash)
            for(var tile=0;tile<3;tile++){
                c.save();c.translate(69+tile*80,76+(tile===1?-22:14));c.rotate((tile-1)*.12)
                box(5,9,74,115,9,muted,ink);box(0,0,74,115,9,paper,ink)
                if(tile===0){for(var p=0;p<5;p++){var px=[20,54,37,20,54][p],py=[29,29,57,85,85][p];disc(px,py,8,paper,ink);disc(px,py,2,ink)}}
                else if(tile===1){box(14,17,46,81,5,paper,ink);box(21,24,32,67,2,paper,ink)}
                else {for(var b=0;b<6;b++){var bx=24+(b%2)*28,by=24+Math.floor(b/2)*31;line(bx,by,bx,by+18);line(bx-4,by+4,bx+4,by+4);line(bx-4,by+13,bx+4,by+13)}}
                c.restore()
            }
            star(96,35,9);star(276,219,8)
        } else if(gameId==="inkling"){
            disc(180,130,97,wash)
            box(87,33,161,192,8,paper,ink)
            c.beginPath();c.moveTo(108,160);c.bezierCurveTo(130,107,154,207,177,146);c.bezierCurveTo(194,106,209,171,227,120);c.stroke()
            path([[171,111],[244,32],[263,49],[190,128],[167,136]],paper,true)
            path([[167,136],[174,115],[188,129]],ink,true)
            line(235,42,253,59);star(65,80,11);star(281,187,9)
        } else if(gameId==="yahtzee"){
            disc(180,133,97,wash)
            die(86,124,82,-.18,5);die(186,119,83,.17,3);die(162,34,66,.13,1)
            line(69,92,52,80);line(80,73,72,53);line(284,168,305,165);line(283,188,300,197)
            star(294,65,10);disc(66,220,3,ink)
        }
    }
}
