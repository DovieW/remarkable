// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15
ClassicFrame {
    id:view;objectName:"solitaireView";gameId:"solitaire";title:"Solitaire"
    summary:finished?"Deal complete":game.draw===3?"Draw Three":"Draw One"
    property string sourcePile:""
    property int sourceIndex:-1
    property int sourceColumn:-1
    property int seenRevision:-1
    property double seenSeed:0
    property var tableauPiles:[[],[],[],[],[],[],[]]
    property bool dragging:false
    property var dragCards:[]
    property real dragX:0
    property real dragY:0
    property real dragOffsetX:0
    property real dragOffsetY:0
    property real dragSpread:0
    property string dropPile:""
    property int dropColumn:-1
    onGameChanged:{
        pending=false
        var next=[],changed=false
        for(var i=0;i<7;i++){
            var cards=(game.tableau||[])[i]||[]
            next.push(JSON.stringify(cards)===JSON.stringify(tableauPiles[i])?tableauPiles[i]:cards)
            changed=changed||next[i]!==tableauPiles[i]
        }
        if(changed)tableauPiles=next
        if(game.revision!==seenRevision||game.seed!==seenSeed){cancelDrag();clearSource()}
        seenRevision=game.revision||0;seenSeed=game.seed||0
    }
    onVisibleChanged:if(!visible){cancelDrag();clearSource()}
    function clearSource(){sourcePile="";sourceIndex=-1;sourceColumn=-1}
    function cardsAt(pile,column){return pile==="waste"?(game.waste||[]):pile==="foundation"?((game.foundations||[])[column]||[]):((game.tableau||[])[column]||[])}
    function movable(pile,column,index){
        var cards=cardsAt(pile,column)
        if(!game.started||finished||index<0||index>=cards.length)return false
        return pile==="tableau"?index>=((game.down||[])[column]||0):index===cards.length-1
    }
    function select(pile,column,index){sourcePile=pile;sourceColumn=column;sourceIndex=index}
    function red(card){var suit=Math.floor(card/13);return suit===1||suit===2}
    function canMove(to,target){
        if(!movable(sourcePile,sourceColumn,sourceIndex)||(sourcePile===to&&sourceColumn===target))return false
        var source=cardsAt(sourcePile,sourceColumn),card=source[sourceIndex],rank=card%13+1,dest=cardsAt(to,target)
        if(to==="foundation")return sourceIndex===source.length-1&&Math.floor(card/13)===target&&rank===dest.length+1
        if(to!=="tableau")return false
        return dest.length?dest[dest.length-1]%13+1===rank+1&&red(dest[dest.length-1])!==red(card):rank===13
    }
    function moveTo(to,target){
        if(!ready||!canMove(to,target))return false
        submit({op:"solitaire_move",from:sourcePile,pile:sourceColumn,index:sourceIndex,to:to,target:target})
        return true
    }
    function choose(pile,column,index){
        if(!ready)return
        if(sourcePile===pile&&sourceColumn===column&&sourceIndex===index){clearSource();return}
        if(sourcePile!==""&&pile!=="waste"&&moveTo(pile,column))return
        if(movable(pile,column,index))select(pile,column,index)
    }
    function autoPlace(pile,column,index){
        if(!ready||!movable(pile,column,index))return
        select(pile,column,index)
        // Prefer a foundation, then an occupied column; never auto-rearrange a
        // whole King column into another empty space for no benefit.
        for(var f=0;f<4;f++)if(moveTo("foundation",f))return
        for(var t=0;t<7;t++)if(cardsAt("tableau",t).length&&moveTo("tableau",t))return
        if(pile!=="tableau"||index>0)for(var e=0;e<7;e++)if(!cardsAt("tableau",e).length&&moveTo("tableau",e))return
    }
    function beginDrag(pile,column,index,offsetX,offsetY){
        if(!ready||!movable(pile,column,index))return false
        select(pile,column,index);dragCards=cardsAt(pile,column).slice(index)
        dragOffsetX=offsetX;dragOffsetY=offsetY
        dragSpread=pile==="tableau"?columns.itemAt(column).spread:0
        dragging=true;return true
    }
    function destinationAt(x,y){
        var lane=Math.floor((x-board.originX+board.gap/2)/(board.cardWidth+board.gap))
        if(lane<0||lane>6||x<board.originX-board.gap/2||x>board.originX+7*(board.cardWidth+board.gap)-board.gap/2||y<0||y>board.height)return null
        if(y<board.cardHeight+board.gap)return lane>=3?{pile:"foundation",column:lane-3}:null
        return {pile:"tableau",column:lane}
    }
    function moveDrag(x,y){
        if(!dragging)return
        dragX=Math.max(0,Math.min(board.width-board.cardWidth,x-dragOffsetX))
        dragY=Math.max(0,Math.min(board.height-board.cardHeight-(dragCards.length-1)*dragSpread,y-dragOffsetY))
        var d=destinationAt(x,y),valid=d&&canMove(d.pile,d.column)
        dropPile=valid?d.pile:"";dropColumn=valid?d.column:-1
    }
    function endDrag(x,y){
        var d=destinationAt(x,y),wasDragging=dragging
        cancelDrag()
        if(wasDragging&&d)moveTo(d.pile,d.column)
    }
    function cancelDrag(){dragging=false;dropPile="";dropColumn=-1;dragCards=[]}
    rules:[
        {title:"Build four foundations",text:"Use all 52 cards to build each suit from Ace to King. On the seven columns, build downward in alternating colors. Only a King, or a sequence beginning with one, can fill an empty column. Hearts and diamonds are outlined; spades and clubs are filled."},
        {title:"Move cards",text:"Tap a face-up card, then its destination, or drag the card and its sequence onto a column or foundation. A valid drop target gets a dark border; an invalid drop leaves the cards in place. Tap the selected card again to cancel. Only the top waste or foundation card can move. Exposing a face-down card turns it over."},
        {title:"Double-tap",text:"Double-tap a card to move it to a foundation if possible, otherwise to the first legal occupied column, then an empty column for a King. With several legal choices, the leftmost is used. A whole King column is not moved to another empty space automatically. UNDO reverses the move. No cards move without your gesture."},
        {title:"Use the stock",text:"Tap the face-down stock to draw one or three cards, depending on the deal. Only the top waste card is playable. When the stock is empty, tap its empty space to recycle the waste without shuffling. There is no limit on stock passes."},
        {title:"Finish in your own time",text:"There is no timer, autoplay, or hint. Ordinary shuffled deals are not guaranteed to be winnable. UNDO reverses the last action, including draws, stock recycling, and exposed cards; up to 256 actions are kept. RESTART DEAL uses the same cards. NEW DEAL offers Draw One or Draw Three."}
    ]
    Item {id:board;objectName:"solitaireBoard";anchors.fill:parent
        readonly property real gap:18*view.unit
        readonly property real cardWidth:Math.min((width-6*gap)/7,height*.24/1.38)
        readonly property real cardHeight:cardWidth*1.38
        readonly property real originX:(width-(7*cardWidth+6*gap))/2
        PlayingCard {objectName:"solitaireStock";x:board.originX;width:board.cardWidth;height:board.cardHeight;unit:view.unit;value:(view.game.stock||[]).length?0:-1;faceDown:(view.game.stock||[]).length>0
            Text {visible:!parent.faceDown;anchors.centerIn:parent;text:(view.game.waste||[]).length?"RECYCLE":"STOCK";font.pixelSize:19*view.unit;color:"#89877e"}
            MouseArea {anchors.fill:parent;enabled:!view.finished&&((view.game.stock||[]).length||(view.game.waste||[]).length);onClicked:{view.clearSource();view.submit({op:"solitaire_draw"})}}
        }
        Item {x:board.originX+board.cardWidth+board.gap;width:board.cardWidth*1.5;height:board.cardHeight
            Repeater {model:Math.min(view.game.draw===3?3:1,(view.game.waste||[]).length)
                PlayingCard {required property int index;readonly property int offset:(view.game.waste||[]).length-Math.min(view.game.draw===3?3:1,(view.game.waste||[]).length)+index
                    objectName:"solitaireWaste-"+index;x:index*board.cardWidth*.22;width:board.cardWidth;height:board.cardHeight;unit:view.unit;value:(view.game.waste||[])[offset]===undefined?-1:view.game.waste[offset];selected:view.sourcePile==="waste"&&offset===view.game.waste.length-1
                    opacity:view.dragging&&selected?0:1
                    SolitaireGesture {controller:view;surface:board;pile:"waste";cardIndex:parent.offset;enabled:parent.offset===(view.game.waste||[]).length-1&&!view.finished}
                }
            }
        }
        Repeater {model:4
            PlayingCard {required property int index;objectName:"solitaireFoundation-"+index;x:board.originX+(index+3)*(board.cardWidth+board.gap);width:board.cardWidth;height:board.cardHeight;unit:view.unit;emptySuit:index
                readonly property var pile:(view.game.foundations||[])[index]||[]
                value:pile.length?pile[pile.length-1]:-1;selected:(view.sourcePile==="foundation"&&view.sourceColumn===index)||(view.dragging&&view.dropPile==="foundation"&&view.dropColumn===index)
                opacity:view.dragging&&view.sourcePile==="foundation"&&view.sourceColumn===index?0:1
                SolitaireGesture {controller:view;surface:board;pile:"foundation";column:parent.index;cardIndex:parent.pile.length-1;enabled:!view.finished}
            }
        }
        Repeater {id:columns;model:7
            Item {id:column;required property int index;objectName:"solitaireColumn-"+index;x:board.originX+index*(board.cardWidth+board.gap);y:board.cardHeight+board.gap*2;width:board.cardWidth;height:board.height-y
                readonly property var cards:view.tableauPiles[index]||[]
                readonly property int down:(view.game.down||[])[index]||0
                readonly property real covered:16*view.unit
                readonly property real spread:Math.min(46*view.unit,(height-board.cardHeight-down*covered)/Math.max(1,cards.length-down-1))
                MouseArea {anchors.fill:parent;enabled:!view.finished;onClicked:view.choose("tableau",column.index,column.cards.length-1)}
                PlayingCard {anchors.top:parent.top;width:board.cardWidth;height:board.cardHeight;unit:view.unit;visible:column.cards.length===0
                    selected:view.dragging&&view.dropPile==="tableau"&&view.dropColumn===column.index
                    MouseArea {anchors.fill:parent;enabled:view.sourcePile!==""&&!view.finished;onClicked:view.choose("tableau",column.index,0)}
                }
                Repeater {model:column.cards
                    PlayingCard {required property int modelData;required property int index;objectName:"solitaireCard-"+column.index+"-"+index;width:board.cardWidth;height:board.cardHeight;unit:view.unit;value:modelData;faceDown:index<column.down
                        y:index<column.down?index*column.covered:column.down*column.covered+(index-column.down)*column.spread
                        selected:(view.sourcePile==="tableau"&&view.sourceColumn===column.index&&index>=view.sourceIndex)||(view.dragging&&view.dropPile==="tableau"&&view.dropColumn===column.index&&index===column.cards.length-1)
                        opacity:view.dragging&&view.sourcePile==="tableau"&&view.sourceColumn===column.index&&index>=view.sourceIndex?0:1
                        SolitaireGesture {controller:view;surface:board;pile:"tableau";column:parent.parent.index;cardIndex:parent.index;enabled:!parent.faceDown&&!view.finished}
                    }
                }
            }
        }
        Item {objectName:"solitaireDragPreview";visible:view.dragging;z:100;x:view.dragX;y:view.dragY;width:board.cardWidth;height:board.cardHeight+Math.max(0,view.dragCards.length-1)*view.dragSpread
            Repeater {model:view.dragCards
                PlayingCard {required property int modelData;required property int index;width:board.cardWidth;height:board.cardHeight;y:index*view.dragSpread;value:modelData;unit:view.unit;selected:true}
            }
        }
    }
}
