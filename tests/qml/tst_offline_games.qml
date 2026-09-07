import QtQuick 2.15
import QtTest 1.2
import "../../build/arcade-qa/HexRules.js" as Rules
Rectangle {
    id:stage;width:1872;height:1872
    property int refreshes:0
    property var ghostBuster:({forceClearNow:function(reason){stage.refreshes++}})
    property var arcade:null
    property var fixture:({})
    SignalSpy {id:commands;signalName:"command"}
    TestCase {
        name:"OfflineArcadeUI";when:windowShown
        function init(){
            var request=new XMLHttpRequest();request.open("GET",Qt.resolvedUrl("../../build/arcade-qa/offline-fixture.json"),false);request.send();stage.fixture=JSON.parse(request.responseText)
            var c=Qt.createComponent("../../build/arcade-qa/Main.qml");compare(c.status,Component.Ready,c.errorString())
            stage.arcade=createTemporaryObject(c,stage,{width:1872,height:1404});verify(arcade!==null);arcade.state=JSON.parse(JSON.stringify(fixture.state));wait(30)
        }
        function cleanup(){commands.target=null}
        function button(name){var item=findChild(arcade,name);verify(item!==null,name);return item}
        function open(id){arcade.page=id;wait(30);var item=button(id+"View");commands.target=item;commands.clear();return item}
        function fits(item){var p=item.mapToItem(arcade,0,0);verify(p.x>=-1&&p.y>=-1&&p.x+item.width<=arcade.width+1&&p.y+item.height<=arcade.height+1,item.objectName+" outside viewport: "+p.x+","+p.y+" "+item.width+"x"+item.height)}
        function test_nine_title_only_tiles(){
            for(var o=0;o<2;o++){
                arcade.width=o?1404:1872;arcade.height=o?1872:1404
                for(var i=0;i<arcade.catalog.length;i++){arcade.page="home";wait(20);var choice=arcade.catalog[i],tile=button("arcadeTile-"+choice.id);fits(tile);mouseClick(tile);compare(arcade.page,choice.id);compare(arcade.pageTitle(),choice.name.toUpperCase())}
            }
        }
        function test_help_setup_cancel_are_read_only(){
            for(var i=0;i<3;i++){
                var id=["hollowkeep","ironbound","hearthlands"][i],v=open(id),before=JSON.stringify(arcade.state)
                mouseClick(button(id+"Help"));verify(v.helpOpen);mouseClick(findChild(button(id+"Guide"),"closeSheet"));verify(!v.helpOpen)
                mouseClick(button(id+"New"));verify(v.setupOpen);mouseClick(findChild(button(id+"Setup"),"closeSheet"));verify(!v.setupOpen)
                compare(commands.count,0);compare(JSON.stringify(arcade.state),before)
            }
        }
        function test_setup_sends_exact_options_and_revision(){
            var v=open("hollowkeep");mouseClick(button("hollowkeepNew"));mouseClick(button("hollowkeepLevel-relaxed"));mouseClick(button("starter-shade"));mouseClick(button("hollowkeepStart"));compare(commands.count,1)
            var c=commands.signalArguments[0][0];compare(c.op,"hollowkeep_new");compare(c.starter,"shade");compare(c.difficulty,"relaxed");compare(c.revision,v.game.revision);verify(c.seed>0&&c.seed<4294967296);verify(v.pending)
        }
        function test_dungeon_target_preview_and_commit(){
            var v=open("hollowkeep"),before=JSON.stringify(arcade.state);verify(v.game.phase==="combat")
            var index=-1;for(var i=0;i<v.game.handCards.length;i++)if(v.game.handCards[i].targets.length){index=i;break}verify(index>=0)
            mouseClick(button("hollowCard-"+index));compare(v.slot,index);var target=v.card.targets[0];mouseClick(button("hollowCell-"+target));compare(v.target,target);compare(commands.count,0);compare(JSON.stringify(arcade.state),before)
            mouseClick(button("hollowCommit"));compare(commands.count,1);compare(commands.signalArguments[0][0].op,"hollowkeep_play");compare(commands.signalArguments[0][0].target,target);verify(v.pending);mouseClick(button("hollowCommit"));compare(commands.count,1)
        }
        function test_squad_move_and_preview(){
            var v=open("ironbound");mouseClick(button("ironUnit-0"));mouseClick(button("ironMoveMode"));verify(v.valid.length>0);var target=v.valid[0];mouseClick(button("ironCell-"+target));compare(v.target,target);verify(button("ironCommit").enabled);compare(commands.count,0)
            mouseClick(button("ironCommit"));compare(commands.count,1);compare(commands.signalArguments[0][0].op,"ironbound_move");compare(commands.signalArguments[0][0].target,target)
        }
        function test_landscape_preview_matches_native(){
            var g=fixture.state.gameData.hearthlands
            for(var i=0;i<fixture.previews.length;i++){var p=fixture.previews[i],actual=Rules.preview(g,p.cell,p.slot,p.rotation);compare(actual.legal,p.result.legal);compare(actual.points,p.result.points);compare(JSON.stringify(actual.progress),JSON.stringify(p.result.progress));compare(actual.completed,p.result.completed)}
        }
        function test_squad_mode_uses_new_snapshot_on_move_and_undo(){
            var v=open("ironbound"),next=JSON.parse(JSON.stringify(v.game));next.mechs[0].moved=true;next.revision++;v.game=next;compare(v.action,"weapon")
            next=JSON.parse(JSON.stringify(v.game));next.mechs[0].moved=false;next.revision++;v.game=next;compare(v.action,"move")
        }
        function test_landscape_rotation_and_commit(){
            var v=open("hearthlands"),before=JSON.stringify(arcade.state),target=fixture.previews[0].cell
            mouseClick(button("hearthOffer-1"));mouseClick(button("hearthRotateRight"));compare(v.tileRotation,1);compare(v.rotation,0);mouseClick(button("hearthCell-"+target));compare(v.target,target);verify(v.prediction.legal);compare(commands.count,0);compare(JSON.stringify(arcade.state),before)
            mouseClick(button("hearthPlace"));compare(commands.count,1);var c=commands.signalArguments[0][0];compare(c.op,"hearthlands_place");compare(c.slot,1);compare(c.rotation,1);compare(c.cell,target)
        }
        function test_quiet_moves_do_not_force_screen_clear(){
            open("ironbound");stage.refreshes=0;var next=JSON.parse(JSON.stringify(arcade.state));next.quietUpdate=true;button("arcadeEndpoint").messageReceived(101,JSON.stringify(next));wait(1350);compare(stage.refreshes,0)
        }
        function test_offline_controls_do_not_flash_while_saving(){
            for(var i=0;i<3;i++){
                var id=["hollowkeep","ironbound","hearthlands"][i],v=open(id),names=[id+"New",id+"Retry",i===0?"hollowCommit":i===1?"ironEnd":"hearthPlace"]
                var alpha=names.map(function(n){return button(n).opacity})
                v.pending=true
                for(var j=0;j<names.length;j++){compare(button(names[j]).opacity,alpha[j]);mouseClick(button(names[j]))}
                compare(commands.count,0);verify(!v.setupOpen);v.pending=false
            }
        }
        function test_layouts_and_screenshots(){
            for(var o=0;o<2;o++){
                arcade.width=o?1404:1872;arcade.height=o?1872:1404
                for(var i=0;i<3;i++){
                    var id=["hollowkeep","ironbound","hearthlands"][i],v=open(id);wait(100)
                    fits(button(id+"Board"));fits(button(id+"New"));fits(button(id+"Help"));fits(button(i===0?"hollowEnd":i===1?"ironEnd":"hearthPlace"))
                    var shot=grabImage(arcade);shot.save("build/arcade-qa/"+id+(o?"-portrait":"-landscape")+".png")
                    v.helpOpen=true;wait(80);grabImage(arcade).save("build/arcade-qa/"+id+"-help"+(o?"-portrait":"-landscape")+".png");v.helpOpen=false
                    v.setup(false);wait(80);fits(button(id+"Start"));grabImage(arcade).save("build/arcade-qa/"+id+"-setup"+(o?"-portrait":"-landscape")+".png");v.setupOpen=false
                }
            }
        }
    }
}
