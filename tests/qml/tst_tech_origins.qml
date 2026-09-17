import QtQuick 2.15
import QtTest 1.2
Rectangle {
    id:stage;width:1872;height:1872
    property var view:null
    property var fixture:({})
    SignalSpy {id:commands;signalName:"command"}
    TestCase {
        name:"TechOriginsUI";when:windowShown
        function item(name){var o=findChild(view,name);verify(o!==null,name);return o}
        function fits(o){var p=o.mapToItem(view,0,0);verify(p.x>=-1&&p.y>=-1&&p.x+o.width<=view.width+1&&p.y+o.height<=view.height+1,o.objectName+" outside viewport: "+p.y+" + "+o.height+" / "+view.height)}
        function init(){
            var request=new XMLHttpRequest();request.open("GET",Qt.resolvedUrl("../../build/arcade-qa/origins-fixture.json"),false);request.send();fixture=JSON.parse(request.responseText)
            var component=Qt.createComponent("../../build/arcade-qa/TechOriginsView.qml");compare(component.status,Component.Ready,component.errorString())
            view=createTemporaryObject(component,stage,{width:1780,height:1190});verify(view!==null);commands.target=view;commands.clear();wait(40)
        }
        function cleanup(){commands.target=null}
        function test_shelf_and_play_fit(){
            for(var o=0;o<2;o++){
                view.width=o?1310:1780;view.height=o?1660:1190;view.unit=o?.75:1;view.screen="origins";wait(50)
                fits(item("originsHelp"));fits(item("origin-car"));grabImage(view).save("build/arcade-qa/origins-shelf-"+o+".png")
                view.selectedStory="car";view.game=fixture.choose;view.screen="play";wait(30)
                fits(item("originsHelp"));fits(item("originCurrentCard"));fits(item("originTimeline"))
                for(var i=0;i<=view.placed.length;i++)verify(item("originGap-"+i).height>=48)
                grabImage(view).save("build/arcade-qa/origins-play-"+o+".png")
                view.game=fixture.explain;wait(30);fits(item("originCurrentCard"));fits(item("originTimeline"));fits(item("originContinue"));fits(item("originLearnMore"))
                grabImage(view).save("build/arcade-qa/origins-explain-"+o+".png")
                view.game=fixture.complete;wait(30);fits(item("originCurrentCard"));fits(item("originTimeline"));fits(item("originNextChapter"))
            }
        }
        function test_silent_receipt_unlocks_input(){
            view.selectedStory="car";view.game=fixture.choose;view.screen="play";wait(30)
            mouseClick(item("originGap-0"));compare(commands.count,1);verify(!view.ready)
            var sent=commands.signalArguments[0][0];compare(sent.op,"tech_origins_place");compare(sent.revision,fixture.choose.revision)
            mouseClick(item("originGap-1"));compare(commands.count,1)
            view.receipt={id:sent.id,status:"rejected"};verify(view.ready);compare(view.screen,"play");compare(view.panel,"")
            mouseClick(item("originGap-1"));compare(commands.count,2)
        }
        function test_all_authored_cards_fit(){
            for(var o=0;o<2;o++){
                view.width=o?1310:1780;view.height=o?1660:1190;view.unit=o?.75:1
                for(var s=0;s<view.content.stories.length;s++){
                    var story=view.content.stories[s];view.selectedStory=story.id
                    for(var c=0;c<4;c++){
                        var ids=story.chapters[c].cards.map(function(card){return card.id})
                        for(var n=0;n<6;n++){
                            var progress={};progress[story.id]={seen:ids,completed:[],session:{chapter:c,order:ids,placed:ids,phase:"explain",revealed:ids[n]}}
                            view.game={active:story.id,progress:progress};view.screen="play";wait(1)
                            fits(item("originCurrentCard"));fits(item("originTimeline"));fits(item("originContinue"));fits(item("originLearnMore"))
                        }
                    }
                }
            }
        }
        function test_reading_and_replay_confirmation(){
            view.selectedStory="car";view.game=fixture.explain;view.screen="play";wait(30)
            mouseClick(item("originLearnMore"));compare(view.panel,"detail");fits(item("originSheet"))
            wait(30);var reading=item("originReading");reading.contentY=Math.max(0,reading.contentHeight-reading.height);wait(30)
            mouseClick(item("originSources"));verify(view.sourcesOpen)
            view.panel="";view.start(1,false);compare(view.confirmChapter,1);compare(commands.count,0)
            mouseClick(item("originReplace"));compare(commands.count,1);verify(commands.signalArguments[0][0].replace)
        }
    }
}
