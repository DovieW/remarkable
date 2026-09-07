// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15
Rectangle {
    id:card
    property int value:-1
    property int emptySuit:-1
    property bool faceDown:false
    property bool selected:false
    property real unit:1
    readonly property int rank:value<0?0:value%13+1
    readonly property int suit:value<0?Math.max(0,emptySuit):Math.floor(value/13)
    readonly property string label:rank===1?"A":rank===11?"J":rank===12?"Q":rank===13?"K":String(rank)
    color:faceDown?"#e4e3db":value<0?"transparent":"#fffef9";radius:7*unit;border.color:selected?"#171713":value<0?"#c5c3ba":"#6e6d65";border.width:selected?4*unit:1.5*unit
    Canvas {visible:card.faceDown;anchors.fill:parent;anchors.margins:12*card.unit
        onPaint:{var c=getContext("2d");c.reset();c.strokeStyle="#9b998e";c.lineWidth=1.5;for(var x=-height;x<width;x+=15*card.unit){c.beginPath();c.moveTo(x,0);c.lineTo(x+height,height);c.stroke()}}
        onWidthChanged:requestPaint();onHeightChanged:requestPaint()
    }
    Row {visible:card.value>=0&&!card.faceDown;anchors.left:parent.left;anchors.top:parent.top;anchors.margins:6*card.unit;spacing:4*card.unit
        Text {text:card.label;font.family:"Noto Serif";font.pixelSize:24*card.unit;font.bold:true;color:"#171713"}
        CardSuit {width:22*card.unit;height:24*card.unit;suit:card.suit;paper:card.color;anchors.verticalCenter:parent.verticalCenter}
    }
    Item {visible:card.value>=0&&!card.faceDown;anchors.centerIn:parent;width:parent.width*.55;height:parent.height*.65
        Text {visible:card.rank===1||card.rank>10;anchors.horizontalCenter:parent.horizontalCenter;anchors.top:parent.top;text:card.label;font.family:"Noto Serif";font.pixelSize:parent.width*.85;color:"#171713"}
        CardSuit {visible:card.rank===1||card.rank>10;anchors.horizontalCenter:parent.horizontalCenter;anchors.bottom:parent.bottom;width:parent.width*.60;height:width;suit:card.suit;paper:card.color}
        Repeater {model:card.rank>=2&&card.rank<=10?card.rank:0
            CardSuit {required property int index;suit:card.suit;paper:card.color;width:parent.width*.31;height:width
                x:card.rank<=3?(parent.width-width)/2:(index<2*Math.floor(card.rank/2)?(index%2)*(parent.width-width):(parent.width-width)/2)
                y:card.rank<=3?index*(parent.height-height)/(card.rank-1):index<2*Math.floor(card.rank/2)?Math.floor(index/2)*(parent.height-height)/Math.max(1,Math.floor(card.rank/2)-1):(parent.height-height)/2
            }
        }
    }
    CardSuit {visible:card.value<0&&card.emptySuit>=0;anchors.centerIn:parent;width:parent.width*.34;height:width;suit:card.emptySuit;ink:"#bbb9b0";paper:"#f6f5f0"}
}
