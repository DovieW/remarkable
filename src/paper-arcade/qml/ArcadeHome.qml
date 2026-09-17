// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15

Item {
    id:shelf
    property var catalog:[]
    property real unit:1
    property bool writable:true
    property bool inklingAvailable:true
    property var recentlyOpened:[]
    property int pageIndex:0
    readonly property int pageCount:Math.max(1,Math.ceil(catalog.length/9))
    readonly property var orderedCatalog:{
        var result=[],used={}
        for(var r=0;r<recentlyOpened.length;r++)for(var c=0;c<catalog.length;c++)
            if(catalog[c].id===recentlyOpened[r]&&!used[catalog[c].id]){result.push(catalog[c]);used[catalog[c].id]=true}
        for(var i=0;i<catalog.length;i++)if(!used[catalog[i].id])result.push(catalog[i])
        return result
    }
    onPageCountChanged:pageIndex=Math.min(pageIndex,pageCount-1)
    onVisibleChanged:if(visible)pageIndex=0
    signal chosen(string gameId)
    Grid {
        id:grid;objectName:"arcadeHomeGrid"
        anchors.fill:parent;anchors.margins:18*shelf.unit
        anchors.bottomMargin:(shelf.pageCount>1?90:18)*shelf.unit
        columns:3;spacing:28*shelf.unit
        Repeater {
            model:shelf.orderedCatalog.slice(shelf.pageIndex*9,(shelf.pageIndex+1)*9)
            Item {
                id:tile
                required property var modelData
                objectName:"arcadeTile-"+modelData.id
                width:(grid.width-2*grid.spacing)/3
                height:(grid.height-2*grid.spacing)/3
                Rectangle {
                    x:4*shelf.unit;y:6*shelf.unit;width:parent.width-4*shelf.unit;height:parent.height-6*shelf.unit
                    radius:13*shelf.unit;color:"#55584b"
                }
                Rectangle {
                    id:face
                    x:gameTap.pressed?3*shelf.unit:0;y:gameTap.pressed?4*shelf.unit:0
                    width:parent.width-4*shelf.unit;height:parent.height-6*shelf.unit
                    radius:13*shelf.unit;color:gameTap.pressed?"#eeefe4":"#fffef9"
                    border.width:1.8*shelf.unit;border.color:"#45483b"
                    Item {
                        anchors.centerIn:parent
                        width:parent.width-48*shelf.unit
                        height:Math.min(parent.height-40*shelf.unit,width*260/360+84*shelf.unit)
                    ArcadeCover {
                        objectName:"arcadeCover-"+tile.modelData.id
                        anchors.top:parent.top
                        anchors.left:parent.left;anchors.right:parent.right
                        anchors.bottom:title.top;anchors.bottomMargin:12*shelf.unit
                        gameId:tile.modelData.id
                    }
                    Text {
                        id:title;objectName:"arcadeTitle-"+tile.modelData.id
                        anchors.left:parent.left;anchors.right:parent.right
                        anchors.bottom:parent.bottom
                        height:60*shelf.unit;text:tile.modelData.name
                        font.family:"Noto Serif";font.pixelSize:(shelf.height>shelf.width?40:35)*shelf.unit;font.bold:true
                        horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter
                        wrapMode:Text.WordWrap;maximumLineCount:2;color:"#25271f"
                    }
                    }
                }
                MouseArea {
                    id:gameTap;anchors.fill:parent;enabled:shelf.writable&&(tile.modelData.id!=="inkling"||shelf.inklingAvailable)
                    onClicked:shelf.chosen(tile.modelData.id)
                }
            }
        }
    }
    Row {
        visible:shelf.pageCount>1
        anchors.bottom:parent.bottom;anchors.bottomMargin:10*shelf.unit;anchors.horizontalCenter:parent.horizontalCenter
        spacing:24*shelf.unit
        ArcadeButton {objectName:"arcadePreviousPage";text:"PREVIOUS";unit:shelf.unit;width:170*shelf.unit;height:56*shelf.unit;enabled:shelf.pageIndex>0;onClicked:shelf.pageIndex--}
        Text {objectName:"arcadePageIndicator";text:(shelf.pageIndex+1)+" / "+shelf.pageCount;height:56*shelf.unit;verticalAlignment:Text.AlignVCenter;font.family:"Noto Sans";font.pixelSize:24*shelf.unit;color:"#45483b"}
        ArcadeButton {objectName:"arcadeNextPage";text:"NEXT";unit:shelf.unit;width:170*shelf.unit;height:56*shelf.unit;enabled:shelf.pageIndex+1<shelf.pageCount;onClicked:shelf.pageIndex++}
    }
}
