import QtQuick 2.15
import QtTest 1.2
Rectangle {
    id:stage;width:1872;height:1872
    property var ghostBuster:({forceClearNow:function(reason){}})
    property var arcade:null
    SignalSpy {id:commands;signalName:"command"}
    TestCase {
        name:"ArcadePolish";when:windowShown
        function copy(value){return JSON.parse(JSON.stringify(value))}
        function item(name,within){var found=findChild(within||arcade,name);verify(found!==null,name);return found}
        function v(){return item(arcade.page==="alchemy"?"alchemyView":"outwitView")}
        function select(page){arcade.page=page;commands.target=v();commands.clear();wait(40)}
        function init(){
            var component=Qt.createComponent("../../build/arcade-qa/Main.qml")
            compare(component.status,Component.Ready,component.errorString())
            stage.arcade=createTemporaryObject(component,stage,{width:1872,height:1404});verify(!!arcade)
            var request=new XMLHttpRequest();request.open("GET",Qt.resolvedUrl("../../build/arcade-qa/fixture.json"),false);request.send()
            arcade.state=JSON.parse(request.responseText);select("alchemy")
        }
        function cleanup(){commands.target=null}
        function change(game,page){var state=copy(arcade.state);state[page||arcade.page]=game;arcade.state=state;wait(30)}
        function receipt(status){var state=copy(arcade.state);state.receipt={id:v().pendingId,status:status};state.busy=false;arcade.state=state;wait(30)}
        function ops(name){return commands.signalArguments.filter(function(args){return args[0].op===name})}
        function makeScene(id){var s=copy(arcade.state.scenarios.merchant);s.id=id;s.turn=0;s.log=[{role:"assistant",body:"Synthetic opening."}];return s}
        function longLog(){
            var s=copy(v().game);s.turn=10;s.log=[{role:"assistant",body:"Synthetic opening."}]
            for(var i=0;i<10;i++){
                s.log.push({role:"user",body:"Inspect a public object. "+i})
                s.log.push({role:"assistant",body:"A synthetic reply for layout testing. ".repeat(10),effect:i===0?"A clue already inspected in this fixture.":"No resources changed.",event:i===0?"clue":"action"})
            }
            return s
        }
        function test_alchemy_editable_slots_and_result(){
            v().choose("Air");v().choose("Air");compare(v().first,"Air");compare(v().second,"Air")
            mouseClick(item("ingredient-0"));v().choose("Fire");compare(v().second,"Air")
            v().choose("Water");mouseClick(item("alchemyMix"));compare(ops("mix").length,1)
            v().act("mix");compare(ops("mix").length,1);verify(item("alchemyMix").enabled);verify(item("alchemyMix").inputBlocked)
            compare(item("alchemyMix").opacity,1);compare(item("clearPair").opacity,1)
            mouseClick(item("alchemyMix"));compare(ops("mix").length,1)
            var state=copy(arcade.state);state.alchemy.elements.push("Steam")
            state.alchemy.last_mix={a:"Fire",b:"Water",result:"Steam",source:"authored",new:true,status:"result"}
            state.receipt={id:v().pendingId,status:"done"};arcade.state=state;wait(50)
            verify(item("alchemyResult").visible);verify(item("alchemyNew").visible);verify(!item("alchemyDiscover").visible)
            mouseClick(item("favoriteResult"));compare(ops("favorite").length,1);compare(ops("favorite")[0][0].name,"Steam")
            mouseClick(item("useAlchemyResult"));compare(v().first,"Steam");compare(v().second,"")
        }
        function test_unknown_pair_requires_separate_explicit_ai(){
            v().choose("Air");v().choose("Air");v().act("alchemy_ai");compare(commands.count,0)
            v().act("mix");var state=copy(arcade.state)
            state.alchemy.last_mix={a:"Air",b:"Air",status:"unknown"};state.receipt={id:v().pendingId,status:"done"};arcade.state=state;wait(40)
            compare(ops("alchemy_ai").length,0);verify(item("alchemyDiscover").visible)
            mouseClick(item("alchemyDiscover"));compare(ops("alchemy_ai").length,1)
            v().act("alchemy_ai");compare(ops("alchemy_ai").length,1)
            receipt("error");compare(v().first,"Air");compare(v().second,"Air");verify(item("alchemyDiscover").enabled)
            v().activeSlot=0;v().choose("Fire");verify(!item("alchemyDiscover").visible)
        }
        function test_collection_scroll_search_favorites_and_recipes(){
            v().sortOrder="recent"
            var game=copy(v().game)
            for(var i=0;i<160;i++)game.elements.push("Element "+String(i).padStart(3,"0"))
            game.elements.push("An Extremely Long Discovery Name")
            game.history=[{a:"Air",b:"Air",result:"Element 001",source:"AI"}];change(game)
            var grid=item("alchemyCollection");grid.contentY=630;wait(20);var before=grid.contentY
            game.favorites=["Element 001"];change(game);compare(grid.contentY,before)
            mouseClick(item("alchemyOriginFilter"));mouseClick(item("filter-favorites"));compare(v().names.length,1)
            mouseClick(item("filter-favorites"));wait(40);compare(grid.contentY,before)
            mouseClick(item("closeSheet",item("alchemySheet")))
            v().openSearch();item("alchemySearch").text="long discovery";wait(40);compare(v().names.length,1)
            mouseClick(item("clearAlchemySearch"));wait(40);compare(v().filter,"");compare(v().names.length,165)
            v().searchOpen=false;mouseClick(item("alchemyRecipes"));verify(item("alchemySheet").visible)
            mouseClick(item("recipe-0"));compare(v().first,"Air");compare(v().second,"Air");compare(v().panel,"")
            compare(ops("alchemy_ai").length,0);compare(ops("mix").length,0)
        }
        function test_durable_scene_drafts_and_exit_flush(){
            select("outwit");var state=copy(arcade.state)
            state.drafts={merchant:{text:"Recovered merchant draft",revision:42}};arcade.state=state;wait(40)
            compare(v().editorText,"Recovered merchant draft")
            v().editorText="A newly edited draft";v().flushDraft();compare(ops("outwit_draft").length,1)
            var saved=copy(v().localDrafts);state=copy(arcade.state);state.drafts=saved
            state.outwit=makeScene("curator");state.scenarios.curator=state.outwit;arcade.state=state;wait(40);compare(v().editorText,"")
            v().editorText="Curator draft";v().flushDraft();saved=copy(v().localDrafts)
            state=copy(arcade.state);state.drafts=saved;state.outwit=state.scenarios.merchant;arcade.state=state;wait(40)
            compare(v().editorText,"A newly edited draft")
            v().editorText="Flush before exit";arcade.unloading();compare(ops("outwit_draft").slice(-1)[0][0].text,"Flush before exit")
            compare(ops("outwit_turn").length,0)
        }
        function test_alchemy_origin_sort_details_and_goals(){
            var game=copy(v().game)
            game.elements.push("Echo","DNA");game.favorites=["Air","DNA"]
            game.recent=game.elements.slice().reverse()
            game.details.Echo={origin:"AI",icon:"music",description:"A reflected sound."}
            game.details.DNA={origin:"AI",icon:"dna",description:"Genetic instructions."};change(game)
            compare(v().sortOrder,"default")
            var recent=game.elements.slice().reverse()
            compare(JSON.stringify(v().names),JSON.stringify(["DNA","Air"].concat(recent.filter(function(n){return n!=="DNA"&&n!=="Air"}))))
            verify(!item("filter-favorites").visible)
            mouseClick(item("alchemyOriginFilter"));mouseClick(item("origin-AI"));compare(v().names.length,2)
            mouseClick(item("filter-favorites"));compare(v().names.length,1);compare(v().names[0],"DNA")
            mouseClick(item("closeSheet",item("alchemySheet")));compare(item("alchemyOriginFilter").text,"AI FAVORITES")
            mouseClick(item("alchemyOriginFilter"));mouseClick(item("filter-favorites"))
            mouseClick(item("closeSheet",item("alchemySheet")))
            mouseClick(item("alchemySort"));verify(item("sort-default").primary)
            mouseClick(item("sort-name"));compare(v().names.join(","),"DNA,Echo");compare(v().panel,"")
            mouseClick(item("alchemySort"));mouseClick(item("sort-recent"));compare(v().names[0],"DNA")
            mouseClick(item("alchemyOriginFilter"));mouseClick(item("origin-builtin"));compare(v().names.length,4)
            mouseClick(item("origin-all"));mouseClick(item("closeSheet",item("alchemySheet")))
            compare(JSON.stringify(v().names),JSON.stringify(recent))
            mouseClick(item("alchemySort"));mouseClick(item("sort-name"))
            compare(JSON.stringify(v().names),JSON.stringify(game.elements.slice().sort(function(a,b){return a.localeCompare(b)})))
            mouseClick(item("alchemySort"));mouseClick(item("sort-default"));compare(v().names.slice(0,2).join(","),"DNA,Air")
            game=copy(game);game.favorites=["Echo"];change(game);compare(v().names.slice(0,2).join(","),"Echo,DNA")
            game=copy(game);game.recent=["Air","DNA","Echo","Water","Fire","Earth"];change(game)
            compare(v().names.slice(0,3).join(","),"Echo,Air,DNA")
            mouseClick(item("alchemySort"));mouseClick(item("sort-recent"));compare(v().names.slice(0,3).join(","),"Air,DNA,Echo")
            mouseClick(item("alchemySort"));mouseClick(item("sort-name"));compare(v().names[0],"Air")
            v().inspected="DNA";v().openPanel("element");compare(item("elementDescription").text,"Genetic instructions.")
            mouseClick(item("alchemyGoals"));verify(item("alchemyGoalList").visible);verify((v().game.goals||[]).length>=35)
            compare(ops("mix").length,0);compare(ops("alchemy_ai").length,0)
        }
        function test_alchemy_settings_prompt_and_header_fit(){
            for(var orientation=0;orientation<2;orientation++){
                arcade.width=orientation?1404:1872;arcade.height=orientation?1872:1404;wait(30)
                var recipes=item("alchemyRecipes"),ai=item("arcadeAiSettings"),help=item("alchemyHelp")
                verify(recipes.mapToItem(arcade,0,0).x>470*arcade.unit)
                verify(help.mapToItem(arcade,0,0).x+help.width<ai.mapToItem(arcade,0,0).x)
                mouseClick(ai);wait(30);verify(item("reasoning-high").primary);verify(item("autoAiOff").primary)
                mouseClick(item("showAlchemyPrompt"));verify(item("alchemyPromptSheet").visible)
                compare(item("alchemyPromptText").text.indexOf(arcade.state.alchemyPrompt),0)
                grabImage(arcade).save("build/arcade-qa/alchemy-prompt-"+orientation+".png")
                item("arcadeSettings").promptOpen=false;wait(20)
                grabImage(arcade).save("build/arcade-qa/alchemy-settings-"+orientation+".png")
                arcade.settingsOpen=false
            }
        }
        function test_drafts_survive_errors_cancel_and_newer_edits(){
            select("outwit");v().editorText="Inspect voucher";v().submit();v().submit()
            compare(ops("outwit_turn").length,1);verify(!item("outwitSend").enabled)
            receipt("error");compare(v().editorText,"Inspect voucher");verify(item("outwitSend").enabled)
            v().submit();receipt("cancelled");compare(v().editorText,"Inspect voucher")
            v().submit();var submitted=ops("outwit_turn").slice(-1)[0][0]
            var state=copy(arcade.state);state.busy=true;state.receipt={id:v().pendingId,status:"pending"};arcade.state=state
            v().editorText="Newer text typed while waiting";v().flushDraft()
            state=copy(arcade.state);state.busy=false;state.receipt={id:v().pendingId,status:"done"}
            state.outwit.turn=1;state.outwit.log.push({role:"user",body:submitted.text},{role:"assistant",body:"Synthetic reply.",effect:"Voucher inspected.",event:"clue"})
            state.drafts={merchant:{text:"",revision:submitted.revision}};arcade.state=state;wait(60)
            compare(v().editorText,"Newer text typed while waiting");verify(item("outwitSend").enabled)
            v().editorText="x".repeat(601);verify(!item("outwitSend").enabled);v().submit();compare(ops("outwit_turn").length,3)
        }
        function test_success_clears_exact_draft_only(){
            select("outwit");v().editorText="Hello";v().submit();var submitted=ops("outwit_turn")[0][0]
            var state=copy(arcade.state);state.outwit.turn=1;state.outwit.log.push({role:"user",body:"Hello"},{role:"assistant",body:"Synthetic reply",effect:"",event:"action"})
            state.drafts={merchant:{text:"",revision:submitted.revision}};state.receipt={id:v().pendingId,status:"done"};arcade.state=state;wait(50)
            compare(v().editorText,"");compare(v().pendingId,"")
        }
        function test_sticky_bottom_respects_reading_and_keyboard(){
            select("outwit");var game=longLog();change(game)
            var conversation=item("outwitConversation");verify(v().nearBottom());v().keyboardOpen=true;wait(70);verify(v().nearBottom())
            v().followTail=false;conversation.contentY=250;wait(30);var y=conversation.contentY
            var state=copy(arcade.state);state.notice="Draft saved.";arcade.state=state;wait(40);compare(conversation.contentY,y)
            game.log.push({role:"user",body:"Next question"},{role:"assistant",body:"Another reply",effect:"No change",event:"action"});game.turn++
            change(game);compare(conversation.contentY,y);verify(item("outwitLatest").visible)
            var latest=item("outwitLatest"),input=item("outwitInput"),p=latest.mapToItem(arcade,0,0),inputP=input.mapToItem(arcade,0,0)
            verify(p.y+latest.height<inputP.y)
            mouseClick(latest);wait(50);verify(v().nearBottom());verify(!latest.visible)
            v().keyboardOpen=false;wait(50);verify(v().nearBottom())
        }
        function test_legacy_clues_actions_and_restart_confirmation(){
            select("outwit");var game=copy(v().game);game.turn=1;game.flags={voucher:true}
            game.log.push({role:"user",body:"Inspect voucher"},{role:"assistant",body:"A reply.\n\nRULES · Voucher verified: 4 coins off.".replace(/\\n/g,"\n")});change(game)
            compare(v().clues().length,1);verify(v().renderedRows[2].dialogue.indexOf("RULES")<0)
            mouseClick(item("outwitActions"));mouseClick(item("starter-0"));verify(v().editorText.length>0);compare(ops("outwit_turn").length,0)
            var original=v().editorText;v().keyboardOpen=false;v().panel="actions";mouseClick(item("starter-1"));verify(item("outwitConfirm").visible);compare(v().editorText,original)
            mouseClick(item("closeSheet",item("outwitConfirm")));compare(v().editorText,original)
            v().panel="scenes";v().restartScene="merchant";mouseClick(item("closeSheet",item("outwitConfirm")));compare(ops("outwit_restart").length,0)
            v().restartScene="merchant";mouseClick(item("confirmOutwit"));compare(ops("outwit_restart").length,1)
        }
        function test_polish_layouts(){
            for(var orientation=0;orientation<2;orientation++){
                arcade.width=orientation?1404:1872;arcade.height=orientation?1872:1404
                select("alchemy");var game=copy(v().game)
                var extras=["Steam","Plant","Tree","Glass","Metal","Cloud","Storm","House","Greenhouse","An Extremely Long Discovery Name","ABCDEFGHIJKLMNOPQRSTUVWXYZabcdef"]
                game.elements=game.elements.concat(extras);game.last_mix={a:"Fire",b:"Water",result:"Steam",source:"authored",new:true,status:"result"}
                game.history=[{a:"Fire",b:"Water",result:"Steam",source:"authored"}];change(game)
                v().first="Fire";v().second="Water"
                for(var variant=0;variant<6;variant++){
                    v().panel=variant===1?"recipes":variant===2?"help":variant===4?"filter":variant===5?"sort":"";v().searchOpen=variant===3;wait(70)
                    var grid=item("alchemyCollection");if(!v().panel)verify(grid.height>240*arcade.unit)
                    grabImage(arcade).save("build/arcade-qa/alchemy-polish-"+orientation+"-"+variant+".png")
                }
                select("outwit");change(longLog());v().latest()
                for(var outVariant=0;outVariant<4;outVariant++){
                    v().panel=outVariant===2?"scenes":outVariant===3?"clues":"";v().keyboardOpen=outVariant===1;wait(70)
                    if(!v().panel){verify(item("outwitConversation").height>300*arcade.unit);var send=item("outwitSend"),pos=send.mapToItem(arcade,0,0);verify(pos.y+send.height<=arcade.height)}
                    grabImage(arcade).save("build/arcade-qa/outwit-polish-"+orientation+"-"+outVariant+".png")
                }
            }
        }
        function storyFixture(){
            var request=new XMLHttpRequest();request.open("GET",Qt.resolvedUrl("../../build/arcade-qa/story-fixture.json"),false);request.send()
            return JSON.parse(request.responseText)
        }
        function test_six_scenes_accessible_in_both_orientations(){
            for(var orientation=0;orientation<2;orientation++){
                arcade.width=orientation?1404:1872;arcade.height=orientation?1872:1404
                arcade.state=storyFixture();select("outwit");v().panel="scenes";wait(60)
                var picker=item("outwitScenePicker")
                for(var n=0;n<v().sceneIds.length;n++){
                    var id=v().sceneIds[n],button=item("openScene-"+id),title=item("sceneTitle-"+id)
                    verify(title.implicitHeight<=title.height+1,id+" title fits")
                    picker.contentY=0;wait(10)
                    var p=button.mapToItem(picker,0,0)
                    picker.contentY=Math.max(0,Math.min(picker.contentHeight-picker.height,p.y+button.height-picker.height+12));wait(20)
                    p=button.mapToItem(picker,0,0);verify(p.y>=0&&p.y+button.height<=picker.height,id+" is reachable")
                    mouseClick(button);compare(ops("outwit_select").pop()[0].scenario,id);compare(v().panel,"")
                    v().panel="scenes";wait(20)
                }
                picker.contentY=0;wait(40);grabImage(arcade).save("build/arcade-qa/outwit-six-scenes-"+orientation+".png")
            }
        }
        function test_natural_conversation_ui_drafts_and_endings(){
            var state=storyFixture();arcade.state=state;select("outwit")
            for(var n=0;n<3;n++){
                var id=["signal","briar","broadcast"][n];state=storyFixture();state.outwit=state.scenarios[id];arcade.state=state;wait(40)
                verify(v().social);verify(!item("outwitClues").visible);compare(item("outwitActions").text,"OPENERS")
                v().panel="actions";wait(20);mouseClick(item("starter-0"));verify(v().editorText.length>0);compare(ops("outwit_turn").length,0)
                v().flushDraft();compare(ops("outwit_draft").pop()[0].scenario,id)
                v().keyboardOpen=false;v().editorText="";v().flushDraft()
                for(var orientation=0;orientation<2;orientation++){
                    arcade.width=orientation?1404:1872;arcade.height=orientation?1872:1404
                    for(var panel=0;panel<3;panel++){
                        v().panel=panel===2?"briefing":"";v().keyboardOpen=panel===1;wait(50)
                        if(!v().panel)verify(item("outwitConversation").height>300*arcade.unit)
                        grabImage(arcade).save("build/arcade-qa/outwit-story-"+id+"-"+orientation+"-"+panel+".png")
                    }
                }
                v().panel="";v().keyboardOpen=false
                var game=copy(v().game);game.turn=24;game.finished=true;game.outcome="unresolved";game.debrief="A synthetic unresolved ending.";change(game,"outwit")
                compare(item("outwitEnding").text,"Unresolved");verify(!item("outwitSend").visible)
                game=copy(game);game.won=true;game.outcome="agreement";change(game,"outwit");compare(item("outwitEnding").text,"An understanding")
            }
        }
    }
}
