import QtQuick 2.15
Canvas {
    property bool selected:false
    onSelectedChanged:requestPaint()
    onWidthChanged:requestPaint()
    onHeightChanged:requestPaint()
    onPaint:{
        var ctx=getContext("2d"),cx=width/2,cy=height/2,r=Math.min(width,height)*0.43
        ctx.clearRect(0,0,width,height);ctx.beginPath()
        for(var i=0;i<10;i++){
            var angle=-Math.PI/2+i*Math.PI/5,rad=i%2?r*0.43:r
            var x=cx+Math.cos(angle)*rad,y=cy+Math.sin(angle)*rad
            if(i===0)ctx.moveTo(x,y);else ctx.lineTo(x,y)
        }
        ctx.closePath();ctx.lineWidth=Math.max(1.5,width/18);ctx.strokeStyle="#171713"
        if(selected){ctx.fillStyle="#171713";ctx.fill()}ctx.stroke()
    }
}
