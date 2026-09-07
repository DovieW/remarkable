// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15
Item {
    id:view;objectName:"conquestView"
    property var game:({})
    property real unit:1
    property int source:-1
    property int target:-1
    property int inspected:-1
    property int ships:0
    property bool helpOpen:false
    property bool setupOpen:false
    property string details:""
    property bool turnPending:false
    signal command(var value)
    readonly property var planets:game.planets||[]
    readonly property var orders:game.orders||[]
    readonly property var fleets:game.fleets||[]
    readonly property var report:game.turn>1?(game.report||[]):[]
    readonly property bool stacked:width<height*.95
    readonly property bool playing:game.winner===-1&&game.turn<10000
    readonly property int focusedPlanet:target>=0?target:source>=0?source:inspected
    readonly property var world:planets[focusedPlanet]||null
    readonly property bool canQueue:playing&&source>=0&&target>=0&&ships>0&&ships<=available()&&orders.length<24
    function name(i){return String.fromCharCode(65+i)}
    function owner(i){return ["You","Rival I","Rival II","Neutral"][i]||"Unknown"}
    function worlds(faction){return planets.filter(function(p){return p.owner===faction}).length}
    function production(){return planets.reduce(function(n,p){return n+(p.owner===0?p.production:0)},0)}
    function growth(p){return p.owner===1||p.owner===2?Math.max(1,Math.floor(p.production*(game.difficulty==="relaxed"?75:game.difficulty==="hard"?125:100)/100)):p.production}
    function available(){
        if(source<0||!planets[source]||planets[source].owner!==0)return 0
        return Math.max(0,orders.reduce(function(n,f){return n-(f.from===source?f.ships:0)},planets[source].ships))
    }
    function eta(){
        if(source<0||target<0||!planets[source]||!planets[target])return 0
        var a=planets[source],b=planets[target]
        return Math.max(1,Math.ceil(Math.sqrt(Math.pow(a.x-b.x,2)+Math.pow(a.y-b.y,2))/2))
    }
    function clearSelection(){source=-1;target=-1;inspected=-1;ships=0}
    function pick(i){
        if(!planets[i])return
        inspected=i
        if(!playing)return
        if(source<0){
            if(planets[i].owner===0){source=i;target=-1;ships=Math.floor(available()/2)||Math.min(1,available())}
        }else if(i===source)clearSelection()
        else target=i
    }
    function changeShips(delta){ships=Math.max(Math.min(1,available()),Math.min(available(),ships+delta))}
    function queueFleet(){
        if(!canQueue||turnPending)return
        command({op:"order",from:source,to:target,ships:ships});clearSelection();details="fleets"
    }
    function nextTurn(){if(playing&&target<0&&!turnPending){turnPending=true;command({op:"end_turn"});clearSelection()}}
    onGameChanged:{
        turnPending=false
        routes.requestPaint()
        // Dependent planet/order bindings must settle before clamping the picker.
        Qt.callLater(function(){
            if(view.source>=0&&(!view.planets[view.source]||view.planets[view.source].owner!==0))view.clearSelection()
            else view.ships=Math.max(0,Math.min(view.ships,view.available()))
        })
    }
    onSourceChanged:routes.requestPaint()
    onTargetChanged:routes.requestPaint()
    onVisibleChanged:if(!visible){helpOpen=false;setupOpen=false}
    Row {
        id:top;anchors.left:parent.left;anchors.right:help.left;anchors.top:parent.top
        height:70*view.unit;spacing:28*view.unit
        Text {text:"Turn "+(view.game.turn||1);font.family:"Noto Serif";font.pixelSize:36*view.unit;font.bold:true;anchors.verticalCenter:parent.verticalCenter;color:"#171713"}
        Text {text:view.worlds(0)+" / "+view.planets.length+" worlds yours   ·   +"+view.production()+" ships / turn";font.pixelSize:21*view.unit;anchors.verticalCenter:parent.verticalCenter;color:"#68665f"}
    }
    ArcadeButton {id:help;objectName:"conquestHelp";anchors.right:parent.right;anchors.top:parent.top;text:"HOW TO PLAY";width:185*view.unit;height:54*view.unit;unit:view.unit;onClicked:view.helpOpen=true}
    Item {
        id:mapArea;anchors.top:top.bottom;anchors.left:parent.left
        width:view.stacked?parent.width:Math.min(parent.width*.59,parent.height-125*view.unit)
        height:board.height+50*view.unit
        Rectangle {
            id:board;objectName:"conquestBoard";anchors.top:parent.top;anchors.horizontalCenter:parent.horizontalCenter
            width:view.stacked?Math.min(parent.width,view.height*.50):parent.width;height:width
            color:"#fbfaf5";border.color:"#c9c8c1";border.width:1*view.unit;radius:10*view.unit
            Canvas {
                id:stars;anchors.fill:parent
                onWidthChanged:requestPaint()
                onHeightChanged:requestPaint()
                onPaint:{
                    var c=getContext("2d");c.clearRect(0,0,width,height)
                    c.strokeStyle="#d3d0c4";c.fillStyle="#d3d0c4";c.lineWidth=view.unit
                    for(var i=0;i<54;i++){
                        var x=(.025+((i*137+31)%947)/1000)*width,y=(.025+((i*227+79)%947)/1000)*height
                        if(i%7===0){c.beginPath();c.moveTo(x-3*view.unit,y);c.lineTo(x+3*view.unit,y);c.moveTo(x,y-3*view.unit);c.lineTo(x,y+3*view.unit);c.stroke()}
                        else c.fillRect(x,y,1.8*view.unit,1.8*view.unit)
                    }
                }
            }
            Canvas {
                id:routes;anchors.fill:parent
                onWidthChanged:requestPaint()
                onHeightChanged:requestPaint()
                onPaint:{
                    var c=getContext("2d");c.clearRect(0,0,width,height)
                    var all=view.fleets.concat(view.orders)
                    if(view.source>=0&&view.target>=0)all.push({from:view.source,to:view.target,owner:0,preview:true})
                    for(var i=0;i<all.length;i++){
                        var f=all[i],a=view.planets[f.from],b=view.planets[f.to];if(!a||!b)continue
                        var ax=(a.x+.5)*width/10,ay=(a.y+.40)*height/10,bx=(b.x+.5)*width/10,by=(b.y+.40)*height/10
                        var angle=Math.atan2(by-ay,bx-ax),inset=width/10*.38
                        ax+=Math.cos(angle)*inset;ay+=Math.sin(angle)*inset;bx-=Math.cos(angle)*inset;by-=Math.sin(angle)*inset
                        c.strokeStyle=f.owner===0?"#171713":"#99968b";c.fillStyle=c.strokeStyle;c.lineWidth=(f.preview?3:1.8)*view.unit
                        c.setLineDash(f.preview?[4*view.unit,5*view.unit]:i>=view.fleets.length?[10*view.unit,6*view.unit]:[])
                        c.beginPath();c.moveTo(ax,ay);c.lineTo(bx,by);c.stroke();c.setLineDash([])
                        c.save();c.translate(f.preview?bx:(ax+bx)/2,f.preview?by:(ay+by)/2);c.rotate(angle)
                        c.beginPath();c.moveTo(7*view.unit,0);c.lineTo(-5*view.unit,-4*view.unit);c.lineTo(-3*view.unit,0);c.lineTo(-5*view.unit,4*view.unit);c.closePath();c.fill();c.restore()
                    }
                }
            }
            Repeater {
                model:view.planets
                ConquestPlanet {
                    required property var modelData
                    required property int index
                    objectName:"planet-"+index
                    x:(modelData.x+.03)*board.width/10;y:(modelData.y+.03)*board.height/10
                    width:board.width/10*.94;height:width
                    faction:modelData.owner;variant:index;label:view.name(index);ships:modelData.ships
                    selected:view.source===index;destination:view.target===index;unit:view.unit
                    onClicked:view.pick(index)
                }
            }
        }
        Row {
            anchors.top:board.bottom;anchors.topMargin:12*view.unit;anchors.horizontalCenter:parent.horizontalCenter;spacing:23*view.unit
            Repeater {
                model:["You","Rival I","Rival II","Neutral"]
                Row {
                    required property string modelData
                    required property int index
                    spacing:7*view.unit
                    Canvas {
                        width:18*view.unit;height:24*view.unit
                        onPaint:{
                            var c=getContext("2d"),s=5*view.unit,x=width/2,y=height/2
                            c.clearRect(0,0,width,height);c.strokeStyle="#171713";c.lineWidth=1.8*view.unit;c.beginPath()
                            if(index===0)c.arc(x,y,s,0,Math.PI*2)
                            else if(index===1){c.moveTo(x,y-s);c.lineTo(x+s,y+s);c.lineTo(x-s,y+s);c.closePath()}
                            else if(index===2)c.rect(x-s,y-s,s*2,s*2)
                            else c.arc(x,y,1.5*view.unit,0,Math.PI*2)
                            c.stroke()
                        }
                    }
                    Text {text:modelData+(index<3?"  "+view.worlds(index):"");font.pixelSize:18*view.unit;color:"#68665f"}
                }
            }
        }
    }
    Item {
        id:commandArea;objectName:"conquestCommands"
        x:view.stacked?0:mapArea.width+30*view.unit
        y:view.stacked?mapArea.y+mapArea.height+12*view.unit:top.height
        width:view.width-x;height:view.height-y
        Flickable {
            id:panel;anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;anchors.bottom:turnControls.top;anchors.bottomMargin:16*view.unit
            contentWidth:width;contentHeight:side.height;clip:true;boundsBehavior:Flickable.StopAtBounds
            Column {
                id:side;width:parent.width;spacing:20*view.unit
                Rectangle {
                    width:parent.width;height:selection.height+44*view.unit;color:"white";border.color:"#c9c8c1";radius:10*view.unit
                    Column {
                        id:selection;anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;anchors.margins:22*view.unit;spacing:16*view.unit
                        Text {
                            objectName:"conquestInstruction";width:parent.width;wrapMode:Text.WordWrap
                            text:view.game.winner>=0?(view.game.winner===0?"The galaxy is yours.":view.owner(view.game.winner)+" wins."):
                                view.source<0?"Choose one of your worlds":view.target<0?"Choose a destination":
                                (view.planets[view.target].owner===0?"Reinforce ":"Attack ")+view.name(view.target)
                            font.family:"Noto Serif";font.pixelSize:31*view.unit;font.bold:true;color:"#171713"
                        }
                        Text {
                            visible:view.source<0&&view.inspected<0;width:parent.width;wrapMode:Text.WordWrap
                            text:view.playing?"Your worlds are dark, with a circle badge.":"Start a new game to play again."
                            font.pixelSize:20*view.unit;color:"#68665f"
                        }
                        Text {
                            visible:view.source>=0;width:parent.width;wrapMode:Text.WordWrap
                            text:view.target<0?"From "+view.name(view.source)+"  /  "+view.available()+" ships available":
                                view.name(view.source)+"  →  "+view.name(view.target)+"  /  "+view.eta()+" turns  /  arrives turn "+((view.game.turn||1)+view.eta())
                            font.pixelSize:22*view.unit;color:"#171713"
                        }
                        Text {
                            visible:!!view.world;width:parent.width;wrapMode:Text.WordWrap
                            text:view.world?view.name(view.focusedPlanet)+" · "+view.owner(view.world.owner)+"   /   "+view.world.ships+" ships\n"+
                                (view.world.owner===3?"After capture: +":"Growth: +")+view.growth(view.world)+" per turn   /   accuracy "+view.world.kill+"%":""
                            font.pixelSize:20*view.unit;color:"#68665f";lineHeight:1.3
                        }
                        Row {
                            visible:view.source>=0&&view.target>=0;width:parent.width;spacing:10*view.unit
                            Repeater {
                                model:["−1","−5","HALF","ALL","+5","+1"]
                                ArcadeButton {
                                    required property string modelData
                                    objectName:"ships-"+modelData;text:modelData;width:(selection.width-50*view.unit)/6;unit:view.unit;enabled:view.available()>0
                                    onClicked:{
                                        if(modelData==="HALF")view.ships=Math.max(1,Math.floor(view.available()/2))
                                        else if(modelData==="ALL")view.ships=view.available()
                                        else view.changeShips(modelData==="−1"?-1:modelData==="−5"?-5:modelData==="+1"?1:5)
                                    }
                                }
                            }
                        }
                        Text {
                            visible:view.source>=0&&view.target>=0;width:parent.width;wrapMode:Text.WordWrap
                            text:view.ships+" to send   /   "+Math.max(0,view.available()-view.ships)+" stay home";font.pixelSize:24*view.unit;font.bold:true;color:"#171713"
                        }
                        Row {
                            visible:view.source>=0;width:parent.width;spacing:12*view.unit
                            ArcadeButton {objectName:"queueFleet";visible:view.target>=0;text:"QUEUE "+view.ships+" SHIPS";width:parent.width-112*view.unit;unit:view.unit;primary:true;enabled:view.canQueue;onClicked:view.queueFleet()}
                            ArcadeButton {objectName:"clearRoute";text:"CLEAR";width:100*view.unit;unit:view.unit;onClicked:view.clearSelection()}
                        }
                    }
                }
                Row {
                    width:parent.width;spacing:12*view.unit
                    ArcadeButton {objectName:"fleetDetails";text:"FLEETS  "+(view.orders.length+view.fleets.length);width:(parent.width-12*view.unit)/2;unit:view.unit;primary:view.details==="fleets";onClicked:view.details=view.details==="fleets"?"":"fleets"}
                    ArcadeButton {objectName:"reportDetails";text:"TURN REPORT";width:(parent.width-12*view.unit)/2;unit:view.unit;primary:view.details==="report";onClicked:view.details=view.details==="report"?"":"report"}
                }
                Column {
                    visible:view.details==="fleets";width:parent.width;spacing:14*view.unit
                    Text {visible:view.orders.length>0;text:"QUEUED · launch on End Turn";font.pixelSize:18*view.unit;font.bold:true;color:"#68665f"}
                    Repeater {
                        model:view.orders
                        Row {
                            required property var modelData
                            required property int index
                            width:side.width;spacing:12*view.unit
                            Text {width:parent.width-125*view.unit;anchors.verticalCenter:parent.verticalCenter;text:view.name(modelData.from)+" → "+view.name(modelData.to)+"   /   "+modelData.ships+" ships\nArrives turn "+modelData.arrival;font.pixelSize:21*view.unit;color:"#171713"}
                            ArcadeButton {objectName:"cancelOrder-"+index;text:"CANCEL";width:113*view.unit;height:52*view.unit;unit:view.unit;onClicked:view.command({op:"cancel_order",index:index})}
                        }
                    }
                    Text {visible:view.fleets.length>0;text:"IN FLIGHT";font.pixelSize:18*view.unit;font.bold:true;color:"#68665f"}
                    Repeater {
                        model:view.fleets
                        Text {required property var modelData;width:side.width;text:view.owner(modelData.owner)+"   /   "+view.name(modelData.from)+" → "+view.name(modelData.to)+"   /   "+modelData.ships+" ships\nArrives in "+(modelData.arrival-view.game.turn)+" turns";wrapMode:Text.WordWrap;font.pixelSize:21*view.unit;color:"#171713"}
                    }
                    Text {visible:!view.orders.length&&!view.fleets.length;text:"No fleets yet.";font.pixelSize:21*view.unit;color:"#68665f"}
                }
                Column {
                    visible:view.details==="report";width:parent.width;spacing:14*view.unit
                    Repeater {model:view.report;Text {required property string modelData;width:side.width;text:modelData;wrapMode:Text.WordWrap;font.family:"Noto Sans";font.pixelSize:22*view.unit;lineHeight:1.2;color:"#171713"}}
                    Text {visible:!view.report.length;text:"Your first turn starts here.";font.pixelSize:21*view.unit;color:"#68665f"}
                }
            }
        }
        Column {
            id:turnControls;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom;spacing:12*view.unit
            Text {visible:view.source>=0&&view.target>=0;width:parent.width;wrapMode:Text.WordWrap;text:"This route is only a preview. Queue it before ending the turn.";font.pixelSize:18*view.unit;color:"#68665f"}
            ArcadeButton {objectName:"endTurn";text:view.orders.length?"LAUNCH "+view.orders.length+" & END TURN":"END TURN";width:parent.width;unit:view.unit;primary:true;enabled:view.playing&&view.target<0;inputBlocked:view.turnPending;suppressDoubleClick:true;onClicked:view.nextTurn()}
            ArcadeButton {objectName:"newGame";text:"NEW GAME";width:parent.width;unit:view.unit;height:48*view.unit;onClicked:{setup.scenario=view.game.scenario||"frontier";setup.difficulty=view.game.difficulty||"standard";view.setupOpen=true}}
        }
    }
    ConquestHelp {anchors.fill:parent;visible:view.helpOpen;unit:view.unit;game:view.game;z:10;onDismissed:view.helpOpen=false}
    ConquestSetup {
        id:setup;anchors.fill:parent;visible:view.setupOpen;unit:view.unit;z:20
        onDismissed:view.setupOpen=false
        onStarted:function(scenario,difficulty){
            view.command({op:"conquest_new",seed:Math.floor(Date.now()%4294967294)+1,scenario:scenario,difficulty:difficulty})
            view.clearSelection();view.details="";view.setupOpen=false
        }
    }
}
