// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15
GameFrame {
    id:view;objectName:"hollowkeepView";gameId:"hollowkeep";title:"Hollowkeep";extraLabel:"DECK & RELICS"
    summary:"Floor "+(game.floor||1)+" / 3     Health "+(game.hp||0)+" / "+(game.maxHp||30)+"     Gold "+(game.gold||0)
    property int slot:-1
    property int target:-1
    property int place:-1
    property bool inventoryOpen:false
    property string inventoryMode:"deck"
    readonly property bool stacked:body.width<body.height
    readonly property var card:(game.handCards||[])[slot]||null
    readonly property var valid:card?card.targets||[]:game.moves||[]
    readonly property var inventory:inventoryMode==="relics"?game.relicCards||[]:inventoryMode==="draw"?(game.draw||[]).map(info):inventoryMode==="discard"?(game.discard||[]).map(info):inventoryMode==="exhaust"?(game.exhaust||[]).map(info):game.deckCards||[]
    guide:[
        {art:"player",title:"Explore, then escape",text:"Tap a revealed floor space, then MOVE. Walking through cleared rooms is free. Nearby enemies begin an encounter on this same board. Defeat each floor's guardian to unlock its stairs; defeat the final Warden to escape."},
        {art:"enemy1",title:"Read the danger",text:"Hatched spaces are enemy attack targets. Enemies commit to those spaces, so moving away can dodge an attack. Tap a monster to inspect it. Sentinels absorb 2 damage per hit; Pierce ignores armor. Burning enemies take their burn damage before acting, then burn decreases by 1."},
        {art:"player",title:"Build your turn",text:"Each turn starts with 3 energy, 2 movement points, and 5 cards. Select a card and a highlighted target; PLAY commits it. Block absorbs damage until your next turn. END TURN lets enemies act, discards the remaining hand, and draws a new one. Empty draw piles reshuffle the discard. Exhausted cards return only next encounter."},
        {art:"enemy2",title:"Use the board",text:"Bash and Shove push enemies and interrupt their next attack. Colliding with a wall or another enemy adds 2 damage. Movement cards do not spend movement points. Lunge closes in; Blink crosses obstacles. Card targets and damage previews appear before you play."},
        {art:"chest",title:"Make a deck that works",text:"Choose a card after each encounter, or SKIP to keep a lean deck. Treasure contains gold and a relic. Relic effects last for the run. DECK & RELICS also shows draw, discard, and exhaust piles."},
        {art:"rest",title:"Rest and trade",text:"Move beside a tent to heal 10 or upgrade one card; each tent works once. Upgrades improve card values. The second floor has a shop: cards cost 20, its relic costs 35, and removing a card costs 15. Your deck must keep at least 5 cards."},
        {art:"stairs",title:"Leave whenever you like",text:"Every committed action is saved, including your exact cards and random state. ARCADE returns to the menu; EXIT goes to AppLoad. REPLAY SEED starts the same dungeon and asks before replacing this run."}
    ]
    function info(code){var all=game.deckCards||[];for(var i=0;i<all.length;i++)if(all[i].code===code)return all[i];return {name:"Card",detail:""}}
    function enemy(p){var all=game.enemies||[];for(var i=0;i<all.length;i++)if(all[i].pos===p)return all[i];return null}
    function danger(p){var all=game.enemies||[];for(var i=0;i<all.length;i++)if((all[i].intent||[]).indexOf(p)>=0&&!all[i].stun)return true;return false}
    function affected(p){if(!card||target<0)return false;if(card.effect==="area"||card.effect==="firearea")return Math.abs(p%9-game.pos%9)+Math.abs(Math.floor(p/9)-Math.floor(game.pos/9))<=card.range;if(card.effect==="chain")return p===target||Math.abs(p%9-target%9)+Math.abs(Math.floor(p/9)-Math.floor(target/9))<=2;return p===target}
    function remaining(e){if(!e||!affected(e.pos)||!card)return e?e.hp:0;var amount=card.power;if(card.effect==="chain"&&e.pos!==target)amount=Math.floor(amount/2);if(e.type===3&&card.effect!=="pierce")amount=Math.max(0,amount-2);return Math.max(0,e.hp-amount)}
    function pickCard(i){slot=slot===i?-1:i;target=card&&card.range===0?game.pos:-1}
    function usePlace(){if(target<0)return;var kind=(game.objects||[])[target];if(kind===3||kind===4)place=target;else submit({op:"hollowkeep_interact",target:target})}
    function interact(choice,index){submit({op:"hollowkeep_interact",target:place,choice:choice,card:index===undefined?-1:index})}
    onExtra:{inventoryMode="deck";inventoryOpen=true}
    onGameChanged:{pending=false;slot=-1;target=-1;if(place>=0&&!(game.objects||[])[place])place=-1}
    Item {
        id:mapArea;width:view.stacked?parent.width:Math.min(parent.width*.57,parent.height);height:board.height
        Rectangle {
            id:board;objectName:"hollowkeepBoard";anchors.horizontalCenter:parent.horizontalCenter
            width:view.stacked?Math.min(parent.width,view.body.height*.54):parent.width;height:width;color:"#e5e4da";radius:8*view.unit;clip:true
            Grid {anchors.fill:parent;columns:9
                Repeater {model:81
                    Rectangle {
                        id:cell;required property int index
                        readonly property bool known:!!(view.game.seen||[])[index]
                        readonly property bool wall:!!(view.game.board||[])[index]
                        readonly property var foe:known?view.enemy(index):null
                        readonly property int object:(view.game.objects||[])[index]||0
                        readonly property bool allowed:view.valid.indexOf(index)>=0
                        objectName:"hollowCell-"+index;width:board.width/9;height:width
                        color:!known?"#deded3":wall?"#b7b8ab":view.target===index?"#dedfcc":"#fffdf5"
                        border.color:view.target===index?"#171713":allowed?"#888d75":"#e1e0d5";border.width:view.target===index?4*view.unit:allowed?2*view.unit:1
                        BoardGlyph {anchors.fill:parent;anchors.margins:10*view.unit;visible:cell.known&&(cell.index===view.game.pos||!!cell.foe||cell.object>0);kind:cell.index===view.game.pos?"player":cell.foe?"enemy"+cell.foe.type:["","stairs","chest","rest","shop"][cell.object]}
                        Canvas {id:hazard;anchors.fill:parent;visible:cell.known&&view.danger(cell.index)
                            Connections {target:view;function onGameChanged(){hazard.requestPaint()}}
                            onWidthChanged:requestPaint()
                            onPaint:{var c=getContext("2d");c.clearRect(0,0,width,height);c.strokeStyle="#8c8d79";c.lineWidth=1.5*view.unit;for(var i=-height;i<width;i+=20*view.unit){c.beginPath();c.moveTo(i,0);c.lineTo(i+height,height);c.stroke()}}
                        }
                        Text {anchors.bottom:parent.bottom;anchors.right:parent.right;anchors.margins:4*view.unit;visible:!!cell.foe;text:cell.foe?(view.card&&view.affected(cell.index)?cell.foe.hp+" → "+view.remaining(cell.foe):cell.foe.hp):"";font.pixelSize:21*view.unit;font.bold:true;color:"#171713";style:Text.Outline;styleColor:"#fffdf5"}
                        Rectangle {visible:cell.allowed&&view.target!==cell.index;anchors.top:parent.top;anchors.right:parent.right;anchors.margins:5*view.unit;width:7*view.unit;height:width;radius:width/2;color:"#424734"}
                        MouseArea {anchors.fill:parent;enabled:cell.known&&!cell.wall;onClicked:view.target=cell.index}
                    }
                }
            }
        }
    }
    Item {
        id:panel;x:view.stacked?0:mapArea.width+28*view.unit;y:view.stacked?mapArea.height+16*view.unit:0;width:parent.width-x;height:parent.height-y
        Column {anchors.fill:parent;spacing:17*view.unit
            Text {width:parent.width;text:view.game.phase==="won"?"You escaped Hollowkeep.":view.game.phase==="lost"?"Your journey ends here.":view.game.phase==="combat"?"Energy "+view.game.energy+"   Move "+view.game.movement+"   Block "+view.game.block:"Explore the keep";font.family:"Noto Serif";font.pixelSize:32*view.unit;font.bold:true;color:"#171713";wrapMode:Text.WordWrap}
            Text {visible:view.finished;width:parent.width;text:"Score "+(view.game.score||0)+"     Best "+(view.game.best||0);font.pixelSize:27*view.unit;color:"#484a3f"}
            Flickable {id:handArea;visible:view.game.phase==="combat";width:parent.width;height:view.stacked?192*view.unit:430*view.unit;contentWidth:width;contentHeight:handGrid.height;clip:true;boundsBehavior:Flickable.StopAtBounds
                Grid {id:handGrid;width:parent.width;columns:view.stacked?5:3;spacing:10*view.unit
                    Repeater {model:view.game.handCards||[]
                        GameCard {required property var modelData;required property int index;objectName:"hollowCard-"+index;unit:view.unit;width:(handGrid.width-(handGrid.columns-1)*handGrid.spacing)/handGrid.columns;height:190*view.unit;info:modelData;selected:view.slot===index;available:modelData.cost<=view.game.energy;onClicked:view.pickCard(index)}
                    }
                }
            }
            Text {visible:view.game.phase==="combat";text:"Draw "+(view.game.draw||[]).length+"   ·   Discard "+(view.game.discard||[]).length+"   ·   Exhaust "+(view.game.exhaust||[]).length;font.pixelSize:20*view.unit;color:"#6c6e60"}
            Text {id:selection;objectName:"hollowSelection";width:parent.width;height:Math.max(64*view.unit,implicitHeight);text:{
                    if(view.card)return view.card.name+"\n"+view.card.detail
                    var e=view.enemy(view.target);if(e)return ["Crawler","Archer","Charger","Sentinel","Wisp","Hexer","The Warden"][e.type]+" · "+e.hp+" health"+(e.type===3?" · 2 armor":"")+(e.burn?" · Burn "+e.burn:"")+(e.stun?" · Stunned":"")
                    var o=(view.game.objects||[])[view.target]||0;if(o)return ["","Stairs"+(view.game.key?" · unlocked":" · guardian holds the key"),"Treasure","Rest site","Shop"][o]
                    return view.game.phase==="combat"?"Choose a card or a space":view.finished?"":"Choose a revealed space"
                }
                font.pixelSize:24*view.unit;color:"#303329";wrapMode:Text.WordWrap}
            Row {width:parent.width;spacing:12*view.unit;visible:!view.finished
                ArcadeButton {objectName:"hollowCommit";unit:view.unit;width:165*view.unit;text:view.card?"PLAY":"MOVE";primary:true;enabled:view.target>=0&&view.valid.indexOf(view.target)>=0;onClicked:view.submit(view.card?{op:"hollowkeep_play",slot:view.slot,target:view.target}:{op:"hollowkeep_move",target:view.target})}
                ArcadeButton {objectName:"hollowUse";visible:!view.card&&!!(view.game.objects||[])[view.target];unit:view.unit;width:160*view.unit;text:"USE";enabled:view.game.phase==="explore"&&Math.abs(view.target%9-view.game.pos%9)+Math.abs(Math.floor(view.target/9)-Math.floor(view.game.pos/9))<=1;onClicked:view.usePlace()}
                ArcadeButton {unit:view.unit;width:130*view.unit;text:"CLEAR";visible:view.slot>=0||view.target>=0;onClicked:{view.slot=-1;view.target=-1}}
                ArcadeButton {objectName:"hollowEnd";unit:view.unit;width:185*view.unit;text:"END TURN";visible:view.game.phase==="combat";suppressDoubleClick:true;onClicked:view.submit({op:"hollowkeep_end"})}
            }
            Text {width:parent.width;visible:!view.card;text:(view.game.report||[]).slice(-1).join("");font.pixelSize:20*view.unit;color:"#666a59";wrapMode:Text.WordWrap}
        }
    }
    ArcadeSheet {visible:view.game.phase==="reward";anchors.fill:parent;unit:view.unit;title:"CHOOSE A CARD";closeLabel:"SKIP";onDismissed:view.submit({op:"hollowkeep_reward",choice:-1})
        Row {anchors.centerIn:parent;width:parent.width;spacing:20*view.unit
            Repeater {model:view.game.rewardCards||[];GameCard {required property var modelData;required property int index;objectName:"hollowReward-"+index;unit:view.unit;info:modelData;width:(parent.width-40*view.unit)/3;height:300*view.unit;onClicked:view.submit({op:"hollowkeep_reward",choice:index})}}
        }
    }
    ArcadeSheet {visible:view.place>=0;anchors.fill:parent;unit:view.unit;title:(view.game.objects||[])[view.place]===3?"REST SITE":"SHOP";onDismissed:view.place=-1
        Column {anchors.centerIn:parent;width:parent.width;spacing:25*view.unit
            Text {visible:(view.game.objects||[])[view.place]===4;text:"Gold "+(view.game.gold||0);font.pixelSize:32*view.unit;font.bold:true}
            Row {visible:(view.game.objects||[])[view.place]===3;spacing:20*view.unit
                ArcadeButton {unit:view.unit;width:300*view.unit;text:"HEAL 10";onClicked:view.interact("heal")}
                ArcadeButton {unit:view.unit;width:300*view.unit;text:"UPGRADE A CARD";onClicked:{view.inventoryMode="upgrade";view.inventoryOpen=true}}
            }
            Row {visible:(view.game.objects||[])[view.place]===4;width:parent.width;spacing:20*view.unit
                Repeater {model:view.game.shopCards||[];GameCard {required property var modelData;required property int index;unit:view.unit;info:modelData.name?{name:modelData.name,cost:modelData.cost,detail:modelData.detail+" · 20 gold"}:{name:"Sold out"};width:(parent.width-40*view.unit)/3;height:250*view.unit;available:!!modelData.name&&view.game.gold>=20;onClicked:if(modelData.name)view.interact("card",index)}}
            }
            Text {visible:(view.game.objects||[])[view.place]===4;width:parent.width;text:(view.game.shopRelicName||"")+" · "+(view.game.shopRelicDetail||"");font.pixelSize:25*view.unit;wrapMode:Text.WordWrap}
            Row {visible:(view.game.objects||[])[view.place]===4;spacing:20*view.unit
                ArcadeButton {unit:view.unit;width:300*view.unit;text:"BUY RELIC · 35";enabled:view.game.shopRelic>=0&&view.game.gold>=35;onClicked:view.interact("relic")}
                ArcadeButton {unit:view.unit;width:300*view.unit;text:"REMOVE CARD · 15";enabled:view.game.gold>=15&&(view.game.deck||[]).length>5;onClicked:{view.inventoryMode="remove";view.inventoryOpen=true}}
            }
        }
    }
    ArcadeSheet {visible:view.inventoryOpen;anchors.fill:parent;unit:view.unit;title:view.inventoryMode==="upgrade"?"UPGRADE A CARD":view.inventoryMode==="remove"?"REMOVE A CARD":"DECK & RELICS";z:12;onDismissed:view.inventoryOpen=false
        Row {id:tabs;visible:view.inventoryMode!=="upgrade"&&view.inventoryMode!=="remove";width:parent.width;spacing:10*view.unit
            Repeater {model:["deck","relics","draw","discard","exhaust"];ArcadeButton {required property string modelData;unit:view.unit;text:modelData.toUpperCase();width:170*view.unit;primary:view.inventoryMode===modelData;onClicked:view.inventoryMode=modelData}}
        }
        Flickable {anchors.top:parent.top;anchors.topMargin:tabs.visible?80*view.unit:0;anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.right:parent.right;contentWidth:width;contentHeight:inventoryGrid.height;clip:true;boundsBehavior:Flickable.StopAtBounds
            Grid {id:inventoryGrid;width:parent.width;columns:3;spacing:20*view.unit
                Repeater {model:view.inventory
                    GameCard {required property var modelData;required property int index;unit:view.unit;info:modelData;width:(inventoryGrid.width-40*view.unit)/3;height:210*view.unit;available:view.inventoryMode!=="upgrade"||modelData.code<100;onClicked:{if(view.inventoryMode==="upgrade"&&modelData.code<100){view.interact("upgrade",index);view.inventoryOpen=false}else if(view.inventoryMode==="remove"){view.interact("remove",index);view.inventoryOpen=false}}}
                }
            }
        }
    }
}
