// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15
import "TechOriginsData.js" as Origins
Item {
    id:view;objectName:"techOriginsView"
    property var game:({})
    property var receipt:({})
    property real unit:1
    property bool busy:false
    property var content:Origins.load(Qt.resolvedUrl("tech-origins/catalog.json"))
    property string screen:"origins"
    property string selectedStory:""
    property string panel:""
    property string inspected:""
    property bool sourcesOpen:false
    property bool readingFromLibrary:false
    property int confirmChapter:-1
    property string pendingId:""
    property bool enterPlay:false
    property int sequence:0
    readonly property bool ready:!busy&&!pendingId
    readonly property bool wide:width>height
    readonly property var story:Origins.story(content,selectedStory)
    readonly property var record:(game.progress||{})[selectedStory]||({})
    readonly property var session:record.session||({})
    readonly property var chapter:(story.chapters||[])[session.chapter||0]||({})
    readonly property var placed:session.placed||[]
    readonly property bool explaining:session.phase==="explain"
    readonly property bool complete:session.phase==="complete"
    readonly property bool storyComplete:(record.completed||[]).length===4
    readonly property string currentId:explaining?(session.revealed||""):(session.order||[])[placed.length]||""
    readonly property var current:entry(currentId)
    signal command(var value)
    function entry(id){return (content.milestones||{})[id]||({})}
    function context(id){return Origins.context(story,id)}
    function select(id){selectedStory=id;screen="chapters";panel=""}
    function submit(value,play){
        if(!ready)return
        value.id="origins-"+Date.now()+"-"+(++sequence);value.revision=game.revision||0
        value.story=selectedStory;pendingId=value.id;enterPlay=!!play;command(value)
    }
    function start(chapter,replace){
        if(!ready)return
        if(session.phase&&session.phase!=="complete"&&!replace){confirmChapter=chapter;return}
        confirmChapter=-1
        submit({op:"tech_origins_start",chapter:chapter,seed:1+Math.floor(Date.now()%4294967294),replace:!!replace},true)
    }
    function read(id){if((record.seen||[]).indexOf(id)<0)return;readingFromLibrary=panel==="library";inspected=id;sourcesOpen=false;panel="detail"}
    function libraryRows(){
        var rows=[];for(var c=0;c<(story.chapters||[]).length;c++)for(var n=0;n<story.chapters[c].cards.length;n++){
            var id=story.chapters[c].cards[n].id;if((record.seen||[]).indexOf(id)>=0)rows.push(id)
        }return rows.sort(function(a,b){return entry(a).earliest-entry(b).earliest||entry(a).latest-entry(b).latest})
    }
    onReceiptChanged:if(pendingId&&receipt.id===pendingId&&receipt.status!=="pending"){
        pendingId="";if(receipt.status==="done"&&enterPlay)screen="play";enterPlay=false
    }
    Row {
        id:toolbar;width:parent.width;height:Math.max(48,62*view.unit);spacing:14*view.unit
        ArcadeButton {objectName:"originsShelf";visible:view.screen!=="origins";text:"ORIGINS";unit:view.unit;width:160*view.unit;height:parent.height;onClicked:{view.screen="origins";view.panel=""}}
        ArcadeButton {objectName:"originsChapters";visible:view.screen==="play";text:"CHAPTERS";unit:view.unit;width:180*view.unit;height:parent.height;onClicked:{view.screen="chapters";view.panel=""}}
        ArcadeButton {objectName:"originsLibrary";visible:view.screen!=="origins";text:"LIBRARY";unit:view.unit;width:155*view.unit;height:parent.height;onClicked:view.panel="library"}
        Item {width:Math.max(0,toolbar.width-(view.screen==="origins"?214:view.screen==="play"?751:557)*view.unit);height:1}
        ArcadeButton {objectName:"originsHelp";text:"HOW TO PLAY";unit:view.unit;width:200*view.unit;height:parent.height;onClicked:view.panel="help"}
    }
    Item {
        id:body;anchors.top:toolbar.bottom;anchors.topMargin:24*view.unit;anchors.bottom:parent.bottom;width:parent.width
        Grid {
            objectName:"originsGrid";visible:view.screen==="origins";anchors.fill:parent;columns:3;spacing:24*view.unit
            Repeater {model:view.content.stories
                Rectangle {
                    required property var modelData
                    objectName:"origin-"+modelData.id;width:(body.width-48*view.unit)/3;height:(body.height-48*view.unit)/3
                    color:"#fffef9";border.color:"#77796e";border.width:1.5*view.unit;radius:10*view.unit
                    TechOriginsArt {anchors.top:parent.top;anchors.topMargin:12*view.unit;anchors.horizontalCenter:parent.horizontalCenter;width:parent.width-30*view.unit;height:parent.height-104*view.unit;kind:modelData.id}
                    Text {anchors.bottom:progress.top;anchors.bottomMargin:13*view.unit;width:parent.width;text:modelData.title;font.family:"Noto Serif";font.bold:true;font.pixelSize:32*view.unit;horizontalAlignment:Text.AlignHCenter;color:"#25271f"}
                    Row {id:progress;anchors.bottom:parent.bottom;anchors.bottomMargin:20*view.unit;anchors.horizontalCenter:parent.horizontalCenter;spacing:8*view.unit
                        Repeater {model:4;Rectangle {required property int index;width:32*view.unit;height:5*view.unit;color:(((view.game.progress||{})[modelData.id]||{}).completed||[]).indexOf(index)>=0?"#25271f":"#ddddd3"}}
                    }
                    MouseArea {anchors.fill:parent;onClicked:view.select(modelData.id)}
                }
            }
        }
        Column {
            visible:view.screen==="chapters";width:parent.width;spacing:26*view.unit
            Row {width:parent.width;spacing:28*view.unit
                TechOriginsArt {kind:view.selectedStory;width:190*view.unit;height:150*view.unit}
                Column {width:parent.width-218*view.unit;spacing:14*view.unit
                    Text {width:parent.width;text:view.story.title||"";font.family:"Noto Serif";font.pixelSize:44*view.unit;font.bold:true;color:"#25271f"}
                    Text {width:parent.width;text:view.story.summary||"";wrapMode:Text.WordWrap;font.pixelSize:26*view.unit;color:"#68665f"}
                    ArcadeButton {objectName:"originsResume";visible:!!view.session.phase;text:"CONTINUE";width:220*view.unit;height:Math.max(48,62*view.unit);unit:view.unit;primary:true;inputBlocked:!view.ready;onClicked:view.submit({op:"tech_origins_resume"},true)}
                }
            }
            Repeater {model:view.story.chapters||[]
                Rectangle {required property var modelData;required property int index
                    objectName:"originChapter-"+index;width:parent.width;height:128*view.unit;color:"white";radius:8*view.unit;border.color:"#b8b9ae"
                    Text {anchors.left:parent.left;anchors.leftMargin:24*view.unit;anchors.verticalCenter:parent.verticalCenter;text:String(index+1).padStart(2,"0");font.family:"Noto Serif";font.pixelSize:40*view.unit;color:"#85877b"}
                    Text {anchors.left:parent.left;anchors.leftMargin:110*view.unit;anchors.right:chapterStatus.left;anchors.rightMargin:20*view.unit;anchors.verticalCenter:parent.verticalCenter;text:modelData.title;font.family:"Noto Serif";font.pixelSize:32*view.unit;wrapMode:Text.WordWrap;color:"#25271f"}
                    Text {id:chapterStatus;anchors.right:parent.right;anchors.rightMargin:28*view.unit;anchors.verticalCenter:parent.verticalCenter;text:(view.record.completed||[]).indexOf(index)>=0?"EXPLORED":"6 CARDS";font.pixelSize:20*view.unit;color:"#68665f"}
                    MouseArea {anchors.fill:parent;enabled:view.ready;onClicked:view.start(index,false)}
                }
            }
        }
        Item {
            id:play;visible:view.screen==="play";anchors.fill:parent
            Text {id:chapterHeading;width:parent.width;height:70*view.unit;text:(view.story.title||"")+"  /  "+(view.chapter.title||"");font.family:"Noto Serif";font.pixelSize:30*view.unit;color:"#25271f";elide:Text.ElideRight}
            Rectangle {
                id:currentCard;objectName:"originCurrentCard";anchors.top:chapterHeading.bottom;width:view.wide?play.width*.35:play.width
                height:cardContent.height+40*view.unit;color:"#fffef9";border.color:"#b8b9ae";radius:9*view.unit
                Column {
                    id:cardContent;x:22*view.unit;y:20*view.unit;width:parent.width-44*view.unit;spacing:17*view.unit
                    Row {width:parent.width;spacing:14*view.unit
                        TechOriginsArt {width:105*view.unit;height:94*view.unit;kind:view.complete?view.selectedStory:view.current.icon||"gear"}
                        Text {width:parent.width-119*view.unit;anchors.verticalCenter:parent.verticalCenter;text:view.complete?(view.storyComplete?view.story.title:"Chapter explored"):view.current.title||"";textFormat:Text.PlainText;font.family:"Noto Serif";font.pixelSize:34*view.unit;font.bold:true;wrapMode:Text.WordWrap;color:"#25271f"}
                    }
                    Text {objectName:"originDefinition";width:parent.width;text:view.complete?(view.storyComplete?view.story.summary:view.chapter.summary):view.current.what||"";textFormat:Text.PlainText;wrapMode:Text.WordWrap;font.pixelSize:26*view.unit;lineHeight:1.15;color:"#414239"}
                    Text {objectName:"originRevealDate";visible:view.explaining;width:parent.width;text:view.explaining?view.current.date||"":"";wrapMode:Text.WordWrap;font.pixelSize:23*view.unit;font.bold:true;color:"#25271f"}
                    Text {objectName:"originWhy";visible:view.explaining;width:parent.width;text:view.explaining?view.context(view.currentId).why||"":"";wrapMode:Text.WordWrap;font.pixelSize:26*view.unit;lineHeight:1.15;color:"#414239"}
                    Text {visible:!view.explaining&&!view.complete;width:parent.width;text:"Tap where it belongs.";font.pixelSize:22*view.unit;color:"#77796e"}
                    Row {visible:view.explaining;spacing:12*view.unit
                        ArcadeButton {objectName:"originContinue";text:"CONTINUE";unit:view.unit;width:190*view.unit;height:Math.max(48,62*view.unit);primary:true;inputBlocked:!view.ready;onClicked:view.submit({op:"tech_origins_continue"},false)}
                        ArcadeButton {objectName:"originLearnMore";text:"LEARN MORE";unit:view.unit;width:205*view.unit;height:Math.max(48,62*view.unit);onClicked:view.read(view.currentId)}
                    }
                    Column {visible:view.complete;width:parent.width;spacing:16*view.unit
                        ArcadeButton {objectName:"originNextChapter";visible:(view.session.chapter||0)<3;text:"NEXT CHAPTER";unit:view.unit;width:280*view.unit;height:Math.max(48,62*view.unit);primary:true;inputBlocked:!view.ready;onClicked:view.start(view.session.chapter+1,false)}
                        ArcadeButton {objectName:"originExploreStory";text:"EXPLORE STORY";unit:view.unit;width:280*view.unit;height:Math.max(48,62*view.unit);primary:(view.session.chapter||0)===3;onClicked:view.panel="library"}
                        ArcadeButton {objectName:"originReplay";text:"REPLAY CHAPTER";unit:view.unit;width:280*view.unit;height:Math.max(48,62*view.unit);inputBlocked:!view.ready;onClicked:view.start(view.session.chapter||0,false)}
                    }
                }
            }
            Column {
                id:timeline;objectName:"originTimeline";x:view.wide?currentCard.width+34*view.unit:0;y:view.wide?chapterHeading.height:chapterHeading.height+currentCard.height+24*view.unit
                width:view.wide?play.width-x:play.width;spacing:0
                Text {width:parent.width;height:40*view.unit;text:view.placed.length+" / 6";horizontalAlignment:Text.AlignRight;font.pixelSize:21*view.unit;color:"#77796e"}
                Repeater {model:view.placed.length+1
                    Column {required property int index;width:timeline.width;spacing:0
                        Item {objectName:"originGap-"+index;visible:!view.explaining&&!view.complete;width:parent.width;height:visible?Math.max(48,54*view.unit):0
                            Rectangle {anchors.verticalCenter:parent.verticalCenter;width:parent.width;height:1*view.unit;color:gapTap.pressed?"#25271f":"#c3c5b8"}
                            Rectangle {anchors.centerIn:parent;width:36*view.unit;height:36*view.unit;radius:18*view.unit;color:gapTap.pressed?"#25271f":"#f6f5f0";border.color:"#a4a899"
                                Rectangle {anchors.centerIn:parent;width:16*view.unit;height:2*view.unit;color:gapTap.pressed?"white":"#68665f"}
                                Rectangle {anchors.centerIn:parent;width:2*view.unit;height:16*view.unit;color:gapTap.pressed?"white":"#68665f"}
                            }
                            MouseArea {id:gapTap;anchors.fill:parent;enabled:view.ready;onClicked:view.submit({op:"tech_origins_place",card:view.currentId,gap:index},false)}
                        }
                        Rectangle {objectName:"originPlaced-"+index;visible:index<view.placed.length;width:parent.width;height:visible?90*view.unit:0;color:view.explaining&&view.placed[index]===view.currentId?"#e7e8dc":"white";border.color:"#b8b9ae";radius:6*view.unit
                            Text {anchors.left:parent.left;anchors.leftMargin:20*view.unit;anchors.right:rowDate.left;anchors.rightMargin:15*view.unit;anchors.verticalCenter:parent.verticalCenter;text:view.entry(view.placed[index]||"").title||"";font.family:"Noto Serif";font.pixelSize:27*view.unit;wrapMode:Text.WordWrap;color:"#25271f"}
                            Text {id:rowDate;width:parent.width*.34;anchors.right:parent.right;anchors.rightMargin:18*view.unit;anchors.verticalCenter:parent.verticalCenter;text:(view.entry(view.placed[index]||"").date||"").split(" · ")[0];font.pixelSize:22*view.unit;horizontalAlignment:Text.AlignRight;wrapMode:Text.WordWrap;color:"#68665f"}
                            MouseArea {anchors.fill:parent;onClicked:view.read(view.placed[index])}
                        }
                    }
                }
            }
        }
    }
    ArcadeSheet {
        id:sheet;objectName:"originSheet";visible:!!view.panel;anchors.fill:parent;unit:view.unit
        title:view.panel==="help"?"How to play":view.panel==="library"?(view.story.title||"")+" · Library":view.entry(view.inspected).title||""
        closeLabel:view.panel==="detail"&&view.readingFromLibrary?"BACK TO LIBRARY":"BACK"
        onDismissed:{view.panel=view.panel==="detail"&&view.readingFromLibrary?"library":"";view.sourcesOpen=false}
        Flickable {
            objectName:"originReading";visible:view.panel!=="library";anchors.fill:parent;clip:true;contentWidth:width;contentHeight:reading.height;boundsBehavior:Flickable.StopAtBounds
            onVisibleChanged:if(visible)contentY=0
            Column {id:reading;width:Math.min(parent.width,1250*view.unit);spacing:26*view.unit
                Repeater {model:view.panel==="help"?[
                    {title:"Follow an invention’s origins",body:"Choose an invention and a chapter. Each chapter contains six breakthroughs. One is already dated on the timeline; read the next card and tap the gap where it belongs."},
                    {title:"No rush, no penalties",body:"A placement that does not fit simply stays unplaced. Try another gap. Correct placements reveal the date and explain why the breakthrough mattered. Tap Continue when you are ready."},
                    {title:"History is not always exact",body:"Some dates are approximate, and different places developed ideas independently. Overlapping date ranges and events in the same year can fit in more than one order."},
                    {title:"Keep exploring",body:"Tap any placed card to read more. Your Library keeps revealed cards for each invention. Chapters can be replayed, and every invention keeps its own progress. Everything works offline."},
                    {title:"A history, not a parts checklist",body:"Some milestones are direct building blocks; others explain techniques, alternatives, or adoption. The explanations make that distinction. An earlier date does not by itself mean one invention caused another."}
                ]:[
                    {title:view.entry(view.inspected).date||"",body:view.entry(view.inspected).what||""},
                    {title:"Why it mattered · "+(view.context(view.inspected).relation||""),body:view.context(view.inspected).why||""},
                    {title:"How it works",body:view.entry(view.inspected).more||""}
                ];Column {required property var modelData;width:reading.width;spacing:10*view.unit
                    Text {width:parent.width;text:modelData.title;textFormat:Text.PlainText;wrapMode:Text.WordWrap;font.family:"Noto Serif";font.pixelSize:31*view.unit;font.bold:true;color:"#25271f"}
                    Text {width:parent.width;text:modelData.body;textFormat:Text.PlainText;wrapMode:Text.WordWrap;font.pixelSize:27*view.unit;lineHeight:1.25;color:"#414239"}
                }}
                ArcadeButton {visible:view.panel==="detail";objectName:"originSources";text:view.sourcesOpen?"HIDE SOURCES":"SOURCES";width:235*view.unit;unit:view.unit;onClicked:view.sourcesOpen=!view.sourcesOpen}
                Repeater {model:view.sourcesOpen?(view.entry(view.inspected).sources||[]):[]
                    Text {required property string modelData;width:reading.width;text:((view.content.sources||{})[modelData]||{}).publisher+" · "+((view.content.sources||{})[modelData]||{}).title+"\n"+((view.content.sources||{})[modelData]||{}).url;textFormat:Text.PlainText;wrapMode:Text.WrapAnywhere;font.pixelSize:23*view.unit;color:"#68665f"}
                }
            }
        }
        ListView {
            objectName:"originLibraryList";visible:view.panel==="library";anchors.fill:parent;clip:true;spacing:14*view.unit;model:view.libraryRows();boundsBehavior:Flickable.StopAtBounds
            header:Column {width:ListView.view.width;spacing:20*view.unit
                Text {width:parent.width;text:(view.record.seen||[]).length+" / 24 explored";font.pixelSize:24*view.unit;color:"#68665f"}
                Text {visible:view.storyComplete;width:parent.width;text:view.story.epilogue||"";wrapMode:Text.WordWrap;font.pixelSize:27*view.unit;color:"#414239"}
                Item {height:10*view.unit;width:1}
            }
            delegate:Rectangle {required property string modelData;width:ListView.view.width;height:105*view.unit;color:"white";border.color:"#b8b9ae";radius:6*view.unit
                Text {anchors.left:parent.left;anchors.leftMargin:24*view.unit;anchors.right:date.left;anchors.rightMargin:20*view.unit;anchors.verticalCenter:parent.verticalCenter;text:view.entry(modelData).title;font.family:"Noto Serif";font.pixelSize:30*view.unit;wrapMode:Text.WordWrap;color:"#25271f"}
                Text {id:date;width:parent.width*.32;anchors.right:parent.right;anchors.rightMargin:24*view.unit;anchors.verticalCenter:parent.verticalCenter;text:view.entry(modelData).date;wrapMode:Text.WordWrap;horizontalAlignment:Text.AlignRight;font.pixelSize:22*view.unit;color:"#68665f"}
                MouseArea {anchors.fill:parent;onClicked:view.read(modelData)}
            }
        }
    }
    ArcadeSheet {objectName:"originConfirm";visible:view.confirmChapter>=0;anchors.fill:parent;unit:view.unit;title:"Start this chapter?";closeLabel:"CANCEL";onDismissed:view.confirmChapter=-1
        Column {width:Math.min(parent.width,1000*view.unit);spacing:32*view.unit
            Text {width:parent.width;text:"Replace the unfinished attempt for this invention? Your explored chapters and Library stay saved.";wrapMode:Text.WordWrap;font.pixelSize:29*view.unit;color:"#414239"}
            ArcadeButton {objectName:"originReplace";text:"REPLACE & START";width:310*view.unit;unit:view.unit;primary:true;inputBlocked:!view.ready;onClicked:view.start(view.confirmChapter,true)}
        }
    }
}
