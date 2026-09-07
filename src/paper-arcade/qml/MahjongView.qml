// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15
ClassicFrame {
    id:view;objectName:"mahjongView";gameId:"mahjong";title:"Mahjong Solitaire"
    summary:finished?"Board cleared":(game.remaining===undefined?144:game.remaining)+" tiles"+(game.blocked?" · No pairs available":"")
    property int selectedTile:-1
    FontLoader {id:tileFont;objectName:"mahjongFont";source:Qt.resolvedUrl("assets/MahjongCJK.otf")}
    onGameChanged:{pending=false;selectedTile=-1}
    function matches(a,b){return a===b||(a>=34&&a<38&&b>=34&&b<38)||(a>=38&&b>=38)}
    function pick(index){
        var tiles=game.tiles||[];if(!tiles[index]||!tiles[index].free)return
        if(selectedTile===index){selectedTile=-1;return}
        if(selectedTile>=0&&matches(tiles[selectedTile].face,tiles[index].face))submit({op:"mahjong_pair",a:selectedTile,b:index})
        else selectedTile=index
    }
    rules:[
        {title:"Clear the Turtle",text:"Remove the 144 tiles in matching pairs. A tile is free only when nothing overlaps it from above and at least its left or right side is open. Tap one free tile, then its matching partner. Tapping another nonmatching free tile changes your selection."},
        {title:"Traditional matches",text:"Circle, bamboo, character, wind, and dragon tiles must have the same face. Any flower matches another flower; any season matches another season. Flowers do not match seasons. The framed blank tile is the white dragon; the bird is one bamboo."},
        {title:"Your choices matter",text:"Every deal begins with at least one complete solution. A different pairing can still leave you blocked. There are no hints, free-tile highlights, reshuffles, or automatic rescues. UNDO restores the last pair, all the way back to the start."},
        {title:"No hurry",text:"There is no timer or score penalty. Progress is saved after each pair. RESTART DEAL restores the same tile arrangement; NEW DEAL creates another solvable Turtle. Traditional characters use a bundled Noto Serif CJK subset under the SIL Open Font License; no system symbol font is required."}
    ]
    Item {id:board;objectName:"mahjongBoard";anchors.fill:parent
        readonly property real tileWidth:Math.min(width/15.4,(height-24*view.unit)/8.4*.76)
        readonly property real tileHeight:tileWidth/.76
        readonly property real originX:(width-15*tileWidth)/2
        readonly property real originY:(height-8*tileHeight)/2
        Repeater {model:view.game.tiles||[]
            MahjongTile {required property var modelData;required property int index;objectName:"mahjongTile-"+index;visible:!modelData.removed;face:modelData.face;faceFont:tileFont.name;unit:view.unit;selected:view.selectedTile===index
                width:board.tileWidth;height:board.tileHeight;x:board.originX+(modelData.x+2)*board.tileWidth/2-modelData.z*4*view.unit;y:board.originY+modelData.y*board.tileHeight/2-modelData.z*4*view.unit;z:modelData.z*200+index
                MouseArea {anchors.fill:parent;onClicked:if(parent.modelData.free)view.pick(parent.index)}
            }
        }
    }
}
