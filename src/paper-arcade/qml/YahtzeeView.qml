// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15
ClassicFrame {
    id:view;objectName:"yahtzeeView";gameId:"yahtzee";title:"Yahtzee";isDeal:false
    summary:finished?"Scorecard complete · Best "+(game.best||0):"Turn "+(game.turn||1)+" / 13"
    property int category:-1
    property int lastTurn:-1
    property int lastRolls:-1
    property double lastSeed:0
    readonly property bool stacked:body.width<body.height
    readonly property var categoryNames:["Aces","Twos","Threes","Fours","Fives","Sixes","Three of a kind","Four of a kind","Full house","Small straight","Large straight","Yahtzee","Chance"]
    readonly property bool allHeld:(game.held||[]).length===5&&(game.held||[]).every(function(v){return v})
    onGameChanged:{
        pending=false
        if(game.turn!==lastTurn||game.rolls!==lastRolls||game.seed!==lastSeed||(game.scores||[])[category]>=0)category=-1
        lastTurn=game.turn||1;lastRolls=game.rolls||0;lastSeed=game.seed||0
    }
    rules:[
        {title:"Thirteen turns",text:"Roll five dice, then choose an unused scorecard category. You may stop after any roll, or reroll some or all dice up to twice more. Tap dice to hold or release them. Select a category and press SCORE to record the result. If it does not qualify, it scores zero."},
        {title:"Upper section",text:"Aces through Sixes score only dice showing that number. An upper subtotal of at least 63 earns 35 bonus points. Every category must be filled once; a zero is a filled entry, not an empty one."},
        {title:"Lower section",text:"Three or four of a kind score the sum of all five dice when at least that many match. Full house is exactly three of one number plus two of another, worth 25. A small straight is any four consecutive numbers, worth 30; a large straight is five, worth 40. Five of a kind scores 50 in Yahtzee. Chance always scores the sum of all dice."},
        {title:"Extra Yahtzees · Hasbro C2406 rules",text:"If Yahtzee is already filled, another five of a kind must fill the matching upper box if empty. Otherwise use Three or Four of a Kind if either is empty. If both are filled, use another empty lower box; Full House and straights receive their fixed scores. If only unmatched upper boxes remain, enter zero there. Each extra Yahtzee also earns 100 bonus points only if the Yahtzee box contains 50, not zero."},
        {title:"Correct a score",text:"UNDO restores the last score entry until the next roll, including any associated bonus. It never reverses a roll. The complete scorecard totals your thirteen entries and bonuses. Your personal best is kept. There are no scoring previews, suggestions, or opponent."}
    ]
    Item {id:diceArea;x:0;y:0;width:view.stacked?parent.width:parent.width*.46;height:view.stacked?255*view.unit:parent.height
        Column {anchors.horizontalCenter:parent.horizontalCenter;y:view.stacked?0:120*view.unit;width:parent.width;spacing:26*view.unit
            Row {objectName:"yahtzeeDiceRow";anchors.horizontalCenter:parent.horizontalCenter;spacing:16*view.unit
                height:Math.min((diceArea.width-64*view.unit)/5,126*view.unit)+33*view.unit
                Repeater {model:5
                    Column {required property int index;spacing:9*view.unit
                        DieFace {objectName:"yahtzeeDie-"+parent.index;width:Math.min((diceArea.width-64*view.unit)/5,126*view.unit);height:width;unit:view.unit;value:(view.game.dice||[])[parent.index]||0;held:!!(view.game.held||[])[parent.index]
                            MouseArea {anchors.fill:parent;enabled:!!view.game.rolls&&!view.finished;onClicked:view.submit({op:"yahtzee_hold",die:parent.parent.index})}
                        }
                        Text {anchors.horizontalCenter:parent.horizontalCenter;text:(view.game.held||[])[parent.index]?"HELD":"";height:24*view.unit;font.pixelSize:19*view.unit;font.bold:true;color:"#171713"}
                    }
                }
            }
            Row {anchors.horizontalCenter:parent.horizontalCenter;spacing:22*view.unit
                ArcadeButton {objectName:"yahtzeeRoll";unit:view.unit;width:210*view.unit;text:!view.game.rolls?"ROLL":view.game.rolls>=3?"NO ROLLS LEFT":"ROLL · "+(3-view.game.rolls)+" LEFT";primary:true;enabled:!view.finished&&(view.game.rolls||0)<3&&!view.allHeld;onClicked:view.submit({op:"yahtzee_roll"})}
                ArcadeButton {objectName:"yahtzeeScore";unit:view.unit;width:185*view.unit;text:"SCORE";enabled:view.category>=0&&!!view.game.rolls&&!view.finished;onClicked:view.submit({op:"yahtzee_score",category:view.category})}
            }
        }
    }
    Item {id:card;objectName:"yahtzeeScorecard";x:view.stacked?0:diceArea.width+40*view.unit;y:view.stacked?diceArea.height:0;width:parent.width-x;height:parent.height-y
        readonly property real rowHeight:Math.min(76*view.unit,(height-175*view.unit)/13)
        Column {width:parent.width;spacing:0
            Repeater {model:13
                Rectangle {required property int index;objectName:"yahtzeeCategory-"+index;width:card.width;height:card.rowHeight;color:view.category===index?"#e7e4d9":"transparent"
                    Rectangle {anchors.bottom:parent.bottom;width:parent.width;height:1;color:index===5?"#171713":"#cecbc0"}
                    Text {anchors.left:parent.left;anchors.leftMargin:20*view.unit;anchors.verticalCenter:parent.verticalCenter;text:view.categoryNames[parent.index];font.family:"Noto Serif";font.pixelSize:28*view.unit;color:"#171713"}
                    Text {objectName:"yahtzeePoints-"+parent.index;anchors.right:parent.right;anchors.rightMargin:25*view.unit;anchors.verticalCenter:parent.verticalCenter
                        text:{var s=(view.game.scores||[])[parent.index];return s===undefined||s<0?"":String(s)}
                        font.pixelSize:29*view.unit;font.bold:true;color:"#171713"}
                    MouseArea {anchors.fill:parent;enabled:!!view.game.rolls&&!view.finished&&(view.game.scores||[])[parent.index]<0;onClicked:view.category=view.category===parent.index?-1:parent.index}
                }
            }
            Row {width:parent.width;height:70*view.unit;spacing:28*view.unit
                Text {anchors.verticalCenter:parent.verticalCenter;text:"Upper "+(view.game.upper||0)+" / 63";font.pixelSize:21*view.unit;color:"#57554d"}
                Text {anchors.verticalCenter:parent.verticalCenter;text:"Bonus "+(view.game.upperBonus||0);font.pixelSize:21*view.unit;color:"#57554d"}
                Text {anchors.verticalCenter:parent.verticalCenter;text:"Yahtzee bonuses "+100*(view.game.bonuses||0);font.pixelSize:21*view.unit;color:"#57554d"}
            }
            Item {width:parent.width;height:75*view.unit
                Text {anchors.left:parent.left;anchors.verticalCenter:parent.verticalCenter;text:"Total";font.family:"Noto Serif";font.pixelSize:36*view.unit;font.bold:true;color:"#171713"}
                Text {anchors.right:parent.right;anchors.rightMargin:25*view.unit;anchors.verticalCenter:parent.verticalCenter;text:view.game.total||0;font.family:"Noto Serif";font.pixelSize:40*view.unit;font.bold:true;color:"#171713"}
            }
        }
    }
}
