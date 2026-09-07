// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15

// Keep the pressed item in place. A separate preview follows the pointer, so
// overlapping cards cannot steal the gesture or break a card's layout bindings.
MouseArea {
    id:gesture
    property var controller
    property Item surface
    property string pile:""
    property int column:0
    property int cardIndex:0
    property real pressX:0
    property real pressY:0
    property int pressRevision:-1
    property bool moved:false
    anchors.fill:parent
    preventStealing:true
    onPressed:function(mouse){pressX=mouse.x;pressY=mouse.y;pressRevision=controller.game.revision||0;moved=false}
    onPositionChanged:function(mouse){
        if(!pressed||!controller.ready||pressRevision!==(controller.game.revision||0))return
        var point=mapToItem(surface,mouse.x,mouse.y),dx=mouse.x-pressX,dy=mouse.y-pressY
        if(!moved&&dx*dx+dy*dy>=Math.pow(12*controller.unit,2)){
            moved=controller.beginDrag(pile,column,cardIndex,pressX,pressY)
        }
        if(moved)controller.moveDrag(point.x,point.y)
    }
    onReleased:function(mouse){
        if(moved){var point=mapToItem(surface,mouse.x,mouse.y);controller.endDrag(point.x,point.y)}
    }
    onCanceled:{controller.cancelDrag();moved=true}
    onClicked:if(!moved&&pressRevision===(controller.game.revision||0))controller.choose(pile,column,cardIndex)
    onDoubleClicked:function(mouse){
        mouse.accepted=true
        if(!moved&&pressRevision===(controller.game.revision||0))controller.autoPlace(pile,column,cardIndex)
    }
}
