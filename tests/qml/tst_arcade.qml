import QtQuick 2.15
import QtTest 1.2
Rectangle {
    // A full-size surface is needed: otherwise portrait grabs are silently cropped.
    id:stage;width:1872;height:1872
    property var ghostBuster:({forceClearNow:function(reason){}})
    property var arcade:null
    SignalSpy {id:commands;signalName:"command"}
    TestCase {
        name:"ArcadeUI";when:windowShown
        function init() {
            var component=Qt.createComponent("../../build/arcade-qa/Main.qml")
            compare(component.status,Component.Ready,component.errorString())
            stage.arcade=createTemporaryObject(component,stage,{width:1872,height:1404})
            verify(stage.arcade!==null)
            var request=new XMLHttpRequest();request.open("GET",Qt.resolvedUrl("../../build/arcade-qa/fixture.json"),false);request.send()
            arcade.state=JSON.parse(request.responseText);arcade.page="conquest"
            commands.target=findChild(arcade,"conquestView");commands.clear();wait(30)
        }
        function cleanup(){commands.target=null}
        function view(){return findChild(arcade,"conquestView")}
        function button(name){var item=findChild(arcade,name);verify(item!==null,name);return item}
        function changeGame(game){var s=JSON.parse(JSON.stringify(arcade.state));s.conquest=game;arcade.state=s}
        function test_selection_and_fleet_controls() {
            var v=view()
            verify(!button("queueFleet").visible)
            v.pick(3);compare(v.source,-1);compare(v.inspected,3);compare(commands.count,0)
            v.pick(0);compare(v.source,0);verify(!button("queueFleet").visible)
            v.pick(3);compare(v.target,3);compare(v.ships,10);verify(button("queueFleet").enabled)
            verify(!button("endTurn").enabled);v.nextTurn();compare(commands.count,0)
            wait(30);mouseClick(button("ships-+1"));compare(v.ships,11)
            v.pick(4);compare(v.source,0);compare(v.target,4);compare(v.ships,11)
            mouseClick(button("ships-ALL"));compare(v.ships,20)
            mouseClick(button("queueFleet"));compare(commands.count,1)
            compare(commands.signalArguments[0][0].op,"order");compare(commands.signalArguments[0][0].ships,20)
            compare(commands.signalArguments[0][0].from,0);compare(commands.signalArguments[0][0].to,4)
            compare(v.source,-1);compare(v.details,"fleets")
            verify(button("endTurn").enabled)
        }
        function test_available_updates_and_cancel() {
            var v=view(),game=JSON.parse(JSON.stringify(v.game))
            v.pick(0);v.pick(3);v.ships=20
            game.orders=[{from:0,to:3,owner:0,ships:14,arrival:4,kill:40}]
            changeGame(game);tryCompare(v,"ships",6);compare(v.available(),6)
            v.changeShips(-100);compare(v.ships,1);v.changeShips(100);compare(v.ships,6)
            v.clearSelection();v.details="fleets";wait(30)
            mouseClick(button("cancelOrder-0"));compare(commands.count,1);compare(commands.signalArguments[0][0].op,"cancel_order")
            game.planets[0].ships=14;changeGame(game);wait(30);v.pick(0);v.pick(4)
            compare(v.available(),0);compare(v.ships,0);verify(!button("queueFleet").enabled)
        }
        function test_help_is_read_only() {
            var before=JSON.stringify(arcade.state)
            mouseClick(button("conquestHelp"));verify(view().helpOpen);verify(button("conquestHelpPanel").visible)
            mouseClick(button("closeConquestHelp"));verify(!view().helpOpen)
            compare(commands.count,0);compare(JSON.stringify(arcade.state),before)
        }
        function test_setup_cancellation_and_options() {
            var before=JSON.stringify(arcade.state)
            mouseClick(button("newGame"));verify(view().setupOpen)
            mouseClick(button("scenario-empires"));mouseClick(button("difficulty-hard"))
            mouseClick(button("keepConquest"));verify(!view().setupOpen)
            compare(commands.count,0);compare(JSON.stringify(arcade.state),before)
            mouseClick(button("newGame"));compare(button("conquestSetup").scenario,"frontier")
            mouseClick(button("scenario-outpost"));mouseClick(button("difficulty-relaxed"));mouseClick(button("startConquest"))
            compare(commands.count,1);compare(commands.signalArguments[0][0].op,"conquest_new")
            compare(commands.signalArguments[0][0].scenario,"outpost");compare(commands.signalArguments[0][0].difficulty,"relaxed")
            verify(!view().setupOpen)
        }
        function test_errors_remain_visible() {
            verify(!button("arcadeStatus").visible)
            var next=JSON.parse(JSON.stringify(arcade.state));next.notice="Could not save the game.";next.writable=false;arcade.state=next
            verify(button("arcadeStatus").visible);verify(!view().enabled)
        }
        function test_finished_game() {
            var game=JSON.parse(JSON.stringify(view().game));game.winner=0;changeGame(game)
            verify(!button("endTurn").enabled);view().pick(0);compare(view().source,-1)
            view().nextTurn();compare(commands.count,0);verify(button("newGame").enabled)
        }
        function test_end_turn_double_tap_is_one_action(){
            var v=view(),end=button("endTurn")
            mouseDoubleClickSequence(end);compare(commands.count,1);verify(v.turnPending);compare(end.opacity,1)
            mouseClick(end);compare(commands.count,1)
            var game=JSON.parse(JSON.stringify(v.game));game.turn++;changeGame(game);verify(!v.turnPending)
            // Even with an immediate acknowledgement, the second half of a
            // double-click must not advance another turn.
            var c=end.clicked.connect(function(){var g=JSON.parse(JSON.stringify(v.game));g.turn++;changeGame(g)})
            wait(500);mouseDoubleClickSequence(end);compare(commands.count,2)
        }
        function test_pages() {
            var choices=["conquest","alchemy","outwit"]
            for(var choice=0;choice<choices.length;choice++){
                arcade.page="home";wait(20);mouseClick(button("arcadeTile-"+choices[choice]));compare(arcade.page,choices[choice])
            }
            var pages=["home","conquest","alchemy","outwit"]
            for(var i=0;i<pages.length;i++){
                arcade.page=pages[i];wait(150)
                var shot=grabImage(arcade);compare(shot.width,1872);compare(shot.height,1404);shot.save("build/arcade-qa/"+pages[i]+".png")
            }
            for(var orientation=0;orientation<2;orientation++){
                arcade.width=orientation?1404:1872;arcade.height=orientation?1872:1404;arcade.page="conquest"
                var v=view();v.clearSelection();wait(100)
                compare(v.stacked,!!orientation)
                var end=button("endTurn"),pos=end.mapToItem(arcade,0,0)
                verify(pos.y>=0&&pos.y+end.height<=arcade.height);verify(pos.x+end.width<=arcade.width)
                var variants=["idle","route","help","setup"]
                for(var k=0;k<variants.length;k++){
                    v.helpOpen=variants[k]==="help";v.setupOpen=variants[k]==="setup"
                    if(variants[k]==="route"){v.pick(0);v.pick(3)}
                    wait(100)
                    var image=grabImage(arcade);compare(image.width,arcade.width);compare(image.height,arcade.height)
                    image.save("build/arcade-qa/conquest-"+variants[k]+(orientation?"-portrait":"")+".png")
                }
                v.helpOpen=false;v.setupOpen=false
            }
            arcade.width=1404;arcade.height=1872
            for(var j=0;j<pages.length;j++){
                arcade.page=pages[j];wait(100)
                var portrait=grabImage(arcade);compare(portrait.height,1872);portrait.save("build/arcade-qa/"+pages[j]+"-portrait.png")
            }
        }
    }
}
