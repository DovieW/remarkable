import QtQuick 2.15
import QtTest 1.2
import net.asivery.AppLoad 1.0
Rectangle {
    id:stage;width:1872;height:1872
    property var ghostBuster:({forceClearNow:function(reason){stage.refreshes++}})
    property int refreshes:0
    property var arcade:null
    property var fixture:({})
    SignalSpy {id:commands;signalName:"command"}
    TestCase {
        name:"ClassicArcadeUI";when:windowShown
        function read(name){var r=new XMLHttpRequest();r.open("GET",Qt.resolvedUrl("../../build/arcade-qa/"+name),false);r.send();return JSON.parse(r.responseText)}
        function init(){
            fixture=read("classic-fixture.json");var component=Qt.createComponent("../../build/arcade-qa/Main.qml");compare(component.status,Component.Ready,component.errorString())
            arcade=createTemporaryObject(component,stage,{width:1872,height:1404});verify(arcade!==null)
            var s=read("fixture.json");s.gameData=fixture.games;s.noticeKind="info";arcade.state=s;wait(40)
        }
        function cleanup(){commands.target=null}
        function item(name){var o=findChild(arcade,name);verify(o!==null,name);return o}
        function open(id){arcade.page=id;wait(50);var v=item(id+"View");commands.target=v;commands.clear();return v}
        function fits(o){var p=o.mapToItem(arcade,0,0);verify(p.x>=-1&&p.y>=-1&&p.x+o.width<=arcade.width+1&&p.y+o.height<=arcade.height+1,o.objectName+" outside viewport")}
        function test_nine_clean_tiles_in_both_orientations(){
            compare(arcade.catalog.length,11)
            for(var o=0;o<2;o++){
                arcade.width=o?1404:1872;arcade.height=o?1872:1404;arcade.page="home";wait(30);verify(!item("arcadeAiSettings").visible)
                var grid=item("arcadeHomeGrid");fits(grid);verify(grid.height>arcade.height*.70)
                for(var i=0;i<9;i++){
                    var id=arcade.catalog[i].id,tile=item("arcadeTile-"+id),cover=item("arcadeCover-"+id),title=item("arcadeTitle-"+id)
                    fits(tile);fits(cover);fits(title);verify(tile.width>300);verify(tile.height>200)
                    compare(cover.gameId,id);verify(cover.width>200);verify(cover.height>150)
                    verify(title.contentHeight<=title.height+1);verify(!title.truncated)
                }
                wait(100)
                grabImage(arcade).save("build/arcade-qa/classics-home-"+(o?"portrait":"landscape")+".png")
            }
            for(var j=0;j<9;j++){arcade.page="home";wait(20);mouseClick(item("arcadeTile-"+arcade.catalog[j].id));compare(arcade.page,arcade.catalog[j].id)}
            arcade.page="alchemy";verify(item("arcadeAiSettings").visible);arcade.page="outwit";verify(item("arcadeAiSettings").visible)
        }
        function test_pagination_recent_order_and_inkling_launch(){
            var home=item("arcadeHome"),endpoint=item("arcadeEndpoint")
            compare(home.pageCount,2);compare(home.pageIndex,0)
            verify(!item("arcadePreviousPage").enabled)
            for(var orientation=0;orientation<2;orientation++){
                arcade.width=orientation?1404:1872;arcade.height=orientation?1872:1404
                mouseClick(item("arcadeNextPage"));compare(home.pageIndex,1)
                verify(!item("arcadeNextPage").enabled);fits(item("arcadeTile-inkling"));fits(item("arcadeNextPage"))
                verify(findChild(arcade,"arcadeTile-conquest")===null)
                wait(60);grabImage(arcade).save("build/arcade-qa/inkling-shelf-"+(orientation?"portrait":"landscape")+".png")
                mouseClick(item("arcadePreviousPage"));compare(home.pageIndex,0)
            }
            var s=JSON.parse(JSON.stringify(arcade.state));s.recentlyOpened=["yahtzee","inkling","solitaire"];s.inklingAvailable=true;arcade.state=s;wait(30)
            compare(home.orderedCatalog[0].id,"yahtzee");compare(home.orderedCatalog[1].id,"inkling");compare(home.orderedCatalog[3].id,"conquest")
            var launches=AppLoadLauncher.launches.length
            mouseClick(item("arcadeTile-inkling"));verify(arcade.pendingInkling!=="");compare(arcade.page,"home");compare(AppLoadLauncher.launches.length,launches)
            var sent=JSON.parse(endpoint.sent[endpoint.sent.length-1].contents);compare(sent.op,"open_app");compare(sent.app,"inkling")
            mouseClick(item("arcadeTile-inkling"));compare(JSON.parse(endpoint.sent[endpoint.sent.length-1].contents).id,sent.id)
            s.receipt={id:sent.id,status:"done"};arcade.state=JSON.parse(JSON.stringify(s));wait(30)
            compare(AppLoadLauncher.launches.length,launches+1);compare(AppLoadLauncher.launches[launches],"inkling");compare(arcade.pendingInkling,"")
            arcade.state=JSON.parse(JSON.stringify(s));compare(AppLoadLauncher.launches.length,launches+1)
            mouseClick(item("arcadeTile-inkling"));sent=JSON.parse(endpoint.sent[endpoint.sent.length-1].contents)
            s.receipt={id:sent.id,status:"error"};arcade.state=JSON.parse(JSON.stringify(s));compare(arcade.pendingInkling,"");compare(AppLoadLauncher.launches.length,launches+1)
            s.inklingAvailable=false;arcade.state=JSON.parse(JSON.stringify(s));mouseClick(item("arcadeTile-inkling"));compare(arcade.pendingInkling,"")
            home.pageIndex=1;arcade.page="solitaire";arcade.page="home";compare(home.pageIndex,0)
        }
        function test_home_preserves_games_and_respects_save_lock(){
            var before=JSON.stringify(arcade.state),state=JSON.parse(before);state.writable=false;arcade.state=state
            mouseClick(item("arcadeTile-solitaire"));compare(arcade.page,"home")
            compare(JSON.stringify(arcade.state),JSON.stringify(state))
            arcade.state=JSON.parse(before);mouseClick(item("arcadeTile-solitaire"));compare(arcade.page,"solitaire")
            compare(JSON.stringify(arcade.state),before)
        }
        function test_rules_and_setup_cancel_do_not_change_games(){
            for(var i=0;i<3;i++){
                var id=["solitaire","mahjong","yahtzee"][i],v=open(id),before=JSON.stringify(arcade.state)
                mouseClick(item(id+"Rules"));verify(v.rulesOpen);mouseClick(findChild(item(id+"Guide"),"closeSheet"));verify(!v.rulesOpen)
                mouseClick(item(id+"New"));verify(v.setupOpen);mouseClick(findChild(item(id+"Setup"),"closeSheet"));verify(!v.setupOpen);compare(commands.count,0);compare(JSON.stringify(arcade.state),before)
            }
        }
        function test_solitaire_draw_and_duplicate_guard(){var v=open("solitaire");mouseClick(item("solitaireStock"));compare(commands.count,1);compare(commands.signalArguments[0][0].op,"solitaire_draw");verify(v.pending);mouseClick(item("solitaireStock"));compare(commands.count,1)}
        function test_solitaire_move_uses_source_and_destination(){
            var v=open("solitaire"),m=fixture.move,card=item("solitaireCard-"+m.pile+"-"+m.index)
            mouseClick(card,card.width/2,10*v.unit);compare(v.sourcePile,"tableau");compare(v.sourceColumn,m.pile);compare(v.sourceIndex,m.index);compare(commands.count,0)
            var target=v.game.tableau[m.target],dest=target.length?item("solitaireCard-"+m.target+"-"+(target.length-1)):item("solitaireColumn-"+m.target)
            mouseClick(dest,dest.width/2,30*v.unit);compare(commands.count,1);var c=commands.signalArguments[0][0];compare(c.op,m.op);compare(c.pile,m.pile);compare(c.index,m.index);compare(c.target,m.target);compare(c.revision,v.game.revision)
        }
        function test_solitaire_setup_draw_three(){var v=open("solitaire");mouseClick(item("solitaireNew"));mouseClick(item("solitaireDraw-3"));mouseClick(item("solitaireStart"));compare(commands.count,1);var c=commands.signalArguments[0][0];compare(c.op,"solitaire_new");compare(c.draw,3);verify(c.seed>0)}
        function gestureGame(v){
            var s=JSON.parse(JSON.stringify(fixture.games.solitaire))
            s.started=true;s.finished=false;s.canUndo=true;s.revision=50;s.tableau=[[0],[8,20],[22],[12],[],[10],[24]]
            s.down=[0,0,0,0,0,0,0];s.foundations=[[],[],[],[]];s.waste=[13];s.stock=[]
            for(var i=0;i<52;i++)if([0,8,20,22,12,10,24,13].indexOf(i)<0)s.stock.push(i)
            v.game=s;wait(30);commands.clear();return s
        }
        function test_solitaire_double_tap_destinations(){
            var v=open("solitaire");gestureGame(v)
            mouseDoubleClickSequence(item("solitaireCard-0-0"));compare(commands.count,1)
            compare(commands.signalArguments[0][0].to,"foundation");compare(commands.signalArguments[0][0].target,0)
            gestureGame(v);mouseDoubleClickSequence(item("solitaireWaste-0"));compare(commands.count,1)
            compare(commands.signalArguments[0][0].from,"waste");compare(commands.signalArguments[0][0].target,1)
            gestureGame(v);var card=item("solitaireCard-1-0");mouseDoubleClickSequence(card,card.width/2,10*v.unit);compare(commands.count,1)
            compare(commands.signalArguments[0][0].to,"tableau");compare(commands.signalArguments[0][0].target,2)
            gestureGame(v);mouseDoubleClickSequence(item("solitaireCard-3-0"));compare(commands.count,0)
        }
        function test_solitaire_drag_stack_and_invalid_drop_both_orientations(){
            for(var o=0;o<2;o++){
                arcade.width=o?1404:1872;arcade.height=o?1872:1404
                var v=open("solitaire"),s=gestureGame(v),board=item("solitaireBoard"),card=item("solitaireCard-1-0"),target=item("solitaireColumn-2")
                var p=target.mapToItem(board,target.width/2,board.height*.35)
                mousePress(card,card.width/2,10*v.unit);mouseMove(board,p.x,p.y,30,Qt.LeftButton)
                verify(v.dragging);compare(v.dragCards.length,2);compare(v.dropColumn,2);compare(v.dropPile,"tableau");fits(item("solitaireDragPreview"))
                mouseRelease(board,p.x,p.y);verify(!v.dragging);compare(commands.count,1)
                var c=commands.signalArguments[0][0];compare(c.from,"tableau");compare(c.pile,1);compare(c.index,0);compare(c.target,2)
                gestureGame(v);card=item("solitaireCard-1-0")
                mousePress(card,card.width/2,10*v.unit);mouseMove(board,-15,board.height/2,30,Qt.LeftButton);verify(v.dragging)
                mouseRelease(board,-15,board.height/2);verify(!v.dragging);compare(commands.count,0);compare(JSON.stringify(v.game),JSON.stringify(s))
            }
        }
        function test_solitaire_drag_waste_foundation_and_cancel(){
            var v=open("solitaire"),s=gestureGame(v),board=item("solitaireBoard"),card=item("solitaireWaste-0"),f=item("solitaireFoundation-1"),p=f.mapToItem(board,f.width/2,f.height/2)
            mouseDrag(card,card.width/2,card.height/2,p.x-card.mapToItem(board,card.width/2,card.height/2).x,p.y-card.mapToItem(board,card.width/2,card.height/2).y)
            compare(commands.count,1);compare(commands.signalArguments[0][0].from,"waste");compare(commands.signalArguments[0][0].target,1)
            s=gestureGame(v);s=JSON.parse(JSON.stringify(s));s.revision++;s.tableau[0]=[14];s.foundations[0]=[0];v.game=s;wait(30)
            card=item("solitaireFoundation-0");var t=item("solitaireColumn-0");p=t.mapToItem(board,t.width/2,100*v.unit)
            mousePress(card,card.width/2,card.height/2);mouseMove(board,p.x,p.y,30,Qt.LeftButton);verify(v.dragging);mouseRelease(board,p.x,p.y)
            compare(commands.count,1);compare(commands.signalArguments[0][0].from,"foundation");compare(commands.signalArguments[0][0].to,"tableau")
            gestureGame(v);card=item("solitaireCard-1-0");mousePress(card,card.width/2,10*v.unit);mouseMove(board,board.width/2,board.height/2,30,Qt.LeftButton);verify(v.dragging)
            s=JSON.parse(JSON.stringify(v.game));s.revision++;v.game=s;verify(!v.dragging);mouseRelease(board,board.width/2,board.height/2);compare(commands.count,0)
        }
        function test_classic_controls_do_not_flash_while_saving(){
            for(var i=0;i<3;i++){
                var id=["solitaire","mahjong","yahtzee"][i],v=open(id),names=[id+"New",id+"Undo"]
                if(id!=="yahtzee")names.push(id+"Restart")
                var opacity=names.map(function(n){return item(n).opacity})
                v.pending=true
                for(var j=0;j<names.length;j++){compare(item(names[j]).opacity,opacity[j]);mouseClick(item(names[j]))}
                compare(commands.count,0);verify(!v.setupOpen)
                v.pending=false
            }
        }
        function test_solitaire_stock_does_not_recreate_unchanged_columns(){
            var v=open("solitaire");gestureGame(v);var card=item("solitaireCard-1-0"),s=JSON.parse(JSON.stringify(v.game))
            s.waste.push(s.stock.pop());s.revision++;v.game=s;wait(30);compare(item("solitaireCard-1-0"),card)
        }
        function test_yahtzee_hold_keeps_layout_and_category(){
            var v=open("yahtzee"),roll=item("yahtzeeRoll"),y=roll.mapToItem(arcade,0,0).y
            mouseClick(item("yahtzeeCategory-12"));compare(v.category,12)
            mouseClick(item("yahtzeeDie-0"));verify(v.pending);compare(roll.opacity,1);mouseClick(item("yahtzeeScore"));compare(commands.count,1)
            var s=JSON.parse(JSON.stringify(v.game));s.held[0]=!s.held[0];s.revision++;v.game=s;wait(30)
            compare(v.category,12);compare(roll.mapToItem(arcade,0,0).y,y)
            s=JSON.parse(JSON.stringify(v.game));s.rolls++;s.revision++;v.game=s;compare(v.category,-1)
        }
        function test_long_solitaire_column_stays_readable(){
            for(var o=0;o<2;o++){
                arcade.width=o?1404:1872;arcade.height=o?1872:1404;var v=open("solitaire"),s=JSON.parse(JSON.stringify(v.game)),cards=[26,27,28,29,30,31]
                for(var r=12;r>=0;r--)cards.push(r+(r%2?13:0))
                s.tableau[6]=cards;s.down[6]=6;v.game=s;wait(30);fits(item("solitaireCard-6-18"));verify(item("solitaireColumn-6").spread>=30*v.unit)
            }
        }
        function test_mahjong_font_and_pair(){
            var v=open("mahjong"),font=item("mahjongFont");tryCompare(font,"status",FontLoader.Ready);compare(font.name,"Paper Arcade Mahjong")
            var pair=fixture.pair;mouseClick(item("mahjongTile-"+pair[0]));compare(v.selectedTile,pair[0]);compare(commands.count,0);mouseClick(item("mahjongTile-"+pair[1]));compare(commands.count,1);var c=commands.signalArguments[0][0];compare(c.op,"mahjong_pair");compare(c.a,pair[0]);compare(c.b,pair[1]);verify(v.pending)
        }
        function test_yahtzee_holds_are_saved_commands(){open("yahtzee");mouseClick(item("yahtzeeDie-1"));compare(commands.count,1);compare(commands.signalArguments[0][0].op,"yahtzee_hold");compare(commands.signalArguments[0][0].die,1)}
        function test_yahtzee_blank_scores_until_committed(){
            var v=open("yahtzee");for(var i=0;i<13;i++)compare(item("yahtzeePoints-"+i).text,"")
            mouseClick(item("yahtzeeCategory-12"));compare(v.category,12);compare(commands.count,0);compare(item("yahtzeePoints-12").text,"");mouseClick(item("yahtzeeScore"));compare(commands.count,1);compare(commands.signalArguments[0][0].op,"yahtzee_score");compare(commands.signalArguments[0][0].category,12)
        }
        function test_layouts_and_quiet_updates(){
            for(var o=0;o<2;o++){
                arcade.width=o?1404:1872;arcade.height=o?1872:1404
                for(var i=0;i<3;i++){
                    var id=["solitaire","mahjong","yahtzee"][i],v=open(id);wait(80)
                    fits(item(id+"New"));fits(item(id+"Undo"));fits(item(id+"Rules"));fits(item(id==="yahtzee"?"yahtzeeScorecard":id+"Board"))
                    if(id==="solitaire"){for(var col=0;col<7;col++){var cards=v.game.tableau[col];if(cards.length)fits(item("solitaireCard-"+col+"-"+(cards.length-1)))}}
                    if(id==="mahjong")for(var t=0;t<144;t++)fits(item("mahjongTile-"+t))
                    grabImage(arcade).save("build/arcade-qa/"+id+"-"+(o?"portrait":"landscape")+".png")
                }
            }
            stage.refreshes=0;var next=JSON.parse(JSON.stringify(arcade.state));next.quietUpdate=true;item("arcadeEndpoint").messageReceived(101,JSON.stringify(next));wait(1300);compare(stage.refreshes,0)
        }
    }
}
