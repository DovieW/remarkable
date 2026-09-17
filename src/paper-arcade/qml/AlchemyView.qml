// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15
Item {
    id:view;objectName:"alchemyView"
    property var game:({})
    property var receipt:({})
    property real unit:1
    property bool busy:false
    property bool autoAi:false
    property string first:""
    property string second:""
    property int activeSlot:0
    property string filter:""
    property string originFilter:"all"
    property bool favoritesOnly:false
    property string sortOrder:"default"
    property string inspected:""
    property string goalSection:"collections"
    property string panel:""
    property bool searchOpen:false
    property string pendingId:""
    property int sequence:0
    property var names:[]
    property var scrollPositions:({})
    property string collectionKey:""
    property int layoutRevision:0
    readonly property bool waiting:busy||pendingId.length>0
    readonly property var mixResult:game.last_mix||({})
    readonly property bool matching:!!first&&!!second&&pair(first,second)===pair(mixResult.a||"",mixResult.b||"")
    readonly property bool hasResult:matching&&mixResult.status==="result"
    readonly property bool uncharted:matching&&(mixResult.status==="unknown"||mixResult.status==="empty")
    signal command(var value)
    function detail(name){return (game.details||{})[name]||({})}
    function openPanel(name){searchOpen=false;panel=name}
    function pair(a,b){return [a.toLowerCase(),b.toLowerCase()].sort().join("|")}
    function choose(name){
        if(waiting)return
        if(activeSlot===0){first=name;activeSlot=1}else second=name
    }
    function clearPair(){first="";second="";activeSlot=0}
    function useResult(){first=mixResult.result;second="";activeSlot=1}
    function act(op){
        if(waiting||!first||!second)return
        if(op==="alchemy_ai"&&(!uncharted||mixResult.status==="empty"))return
        pendingId="alchemy-"+Date.now()+"-"+(++sequence)
        command({op:op,a:first,b:second,id:pendingId})
    }
    function loadRecipe(row){if(waiting)return;first=row.a;second=row.b;activeSlot=1;panel=""}
    function favorite(name){if(!waiting)command({op:"favorite",name:name})}
    function refreshCollection(){
        if(!collection)return
        var key=originFilter+"|"+favoritesOnly+"|"+sortOrder+"|"+filter.toLowerCase(),previous=names
        var positions=Object.assign({},scrollPositions)
        positions[collectionKey]=collection.contentY
        scrollPositions=positions
        var items=(game.elements||[]).slice()
        if(sortOrder==="name")items.sort(function(a,b){return a.localeCompare(b)})
        else {
            var recent=game.recent||[]
            items=recent.concat(items.slice().reverse().filter(function(name){return recent.indexOf(name)<0}))
            if(sortOrder==="default"){
                var favorites=game.favorites||[]
                items=items.filter(function(name){return favorites.indexOf(name)>=0}).concat(
                    items.filter(function(name){return favorites.indexOf(name)<0}))
            }
        }
        items=items.filter(function(name){
            return name.toLowerCase().indexOf(filter.toLowerCase())>=0&&
                (!favoritesOnly||(game.favorites||[]).indexOf(name)>=0)&&
                (originFilter==="all"||detail(name).origin===originFilter)
        })
        if(key===collectionKey&&JSON.stringify(items)===JSON.stringify(previous))return
        var y=positions[key]||0
        if(key===collectionKey&&previous.length){
            var index=Math.max(0,Math.floor(collection.contentY/collection.cellHeight)*collection.columns)
            var anchor=previous[index],newIndex=items.indexOf(anchor)
            if(newIndex>=0)y=Math.floor(newIndex/collection.columns)*collection.cellHeight+collection.contentY%collection.cellHeight
        }
        collectionKey=key;names=items
        var revision=++layoutRevision
        Qt.callLater(function(){
            if(revision!==layoutRevision)return
            collection.forceLayout()
            collection.contentY=Math.max(0,Math.min(y,collection.contentHeight-collection.height))
        })
    }
    function openSearch(){searchOpen=true;search.activate()}
    function clearSearch(){search.text="";filter=""}
    onGameChanged:refreshCollection()
    onFilterChanged:refreshCollection()
    onOriginFilterChanged:refreshCollection()
    onFavoritesOnlyChanged:refreshCollection()
    onSortOrderChanged:refreshCollection()
    onReceiptChanged:if(receipt.id===pendingId&&receipt.status!=="pending")pendingId=""
    onVisibleChanged:if(!visible)searchOpen=false
    Component.onCompleted:refreshCollection()
    Column {
        id:workbench;width:parent.width;spacing:18*view.unit
        Row {
            width:parent.width;height:116*view.unit;spacing:18*view.unit
            Repeater {
                model:2
                Rectangle {
                    required property int index
                    objectName:"ingredient-"+index
                    readonly property string ingredient:index===0?view.first:view.second
                    width:(workbench.width-338*view.unit)/2;height:parent.height;radius:8*view.unit
                    color:view.activeSlot===index?"white":"#eeede5";border.color:"#171713";border.width:(view.activeSlot===index?3:1)*view.unit
                    ElementIcon {id:slotIcon;name:parent.ingredient;kind:view.detail(name).icon||"";anchors.left:parent.left;anchors.leftMargin:22*view.unit;anchors.verticalCenter:parent.verticalCenter;width:66*view.unit;height:width}
                    Text {
                        anchors.left:slotIcon.right;anchors.leftMargin:18*view.unit;anchors.right:parent.right;anchors.rightMargin:18*view.unit;anchors.verticalCenter:parent.verticalCenter
                        text:parent.ingredient||(index===0?"First element":"Second element");textFormat:Text.PlainText;wrapMode:Text.Wrap;maximumLineCount:2
                        font.family:"Noto Serif";font.pixelSize:30*view.unit;fontSizeMode:Text.Fit;minimumPixelSize:22*view.unit;color:parent.ingredient?"#171713":"#68665f"
                    }
                    MouseArea {anchors.fill:parent;enabled:!view.waiting;onClicked:view.activeSlot=index;onPressAndHold:if(parent.ingredient){view.inspected=parent.ingredient;view.openPanel("element")}}
                }
            }
            ArcadeButton {objectName:"alchemyMix";text:view.autoAi?"MIX · AUTO AI":"MIX";width:176*view.unit;height:parent.height;primary:true;unit:view.unit;enabled:!view.busy&&!!view.first&&!!view.second;inputBlocked:view.pendingId.length>0;onClicked:view.act("mix")}
            ArcadeButton {objectName:"clearPair";text:"CLEAR";width:108*view.unit;height:parent.height;unit:view.unit;enabled:!view.busy&&(!!view.first||!!view.second);inputBlocked:view.pendingId.length>0;onClicked:view.clearPair()}
        }
        Rectangle {
            objectName:"alchemyResult"
            visible:!view.searchOpen&&(view.hasResult||view.uncharted);width:parent.width;height:visible?180*view.unit:0
            radius:8*view.unit;color:"#e8e7dd";border.color:"#c9c8c1"
            ElementIcon {id:resultIcon;visible:view.hasResult;name:view.mixResult.result||"";kind:view.detail(name).icon||"";anchors.left:parent.left;anchors.leftMargin:22*view.unit;anchors.verticalCenter:parent.verticalCenter;width:90*view.unit;height:width}
            Column {
                anchors.left:parent.left;anchors.leftMargin:(view.hasResult?135:24)*view.unit;anchors.right:resultActions.left;anchors.rightMargin:24*view.unit;anchors.verticalCenter:parent.verticalCenter;spacing:7*view.unit
                Row {
                    spacing:16*view.unit
                    Text {text:view.hasResult?(view.detail(view.mixResult.result).origin==="AI"?"AI DISCOVERY":"BUILT-IN DISCOVERY"):view.mixResult.status==="empty"?"NO DISCOVERY":"UNCHARTED";font.pixelSize:17*view.unit;font.letterSpacing:2*view.unit;color:"#68665f"}
                    Text {objectName:"alchemyNew";visible:view.hasResult&&!!view.mixResult.new;text:"NEW";font.pixelSize:17*view.unit;font.bold:true;color:"#171713"}
                }
                Text {width:parent.width;text:view.hasResult?view.mixResult.result:view.mixResult.status==="empty"?"No discovery this time.":"No offline recipe for this pair.";textFormat:Text.PlainText;wrapMode:Text.Wrap;font.family:"Noto Serif";font.pixelSize:32*view.unit;color:"#171713"}
                Text {width:parent.width;text:view.hasResult?(view.detail(view.mixResult.result).description||""):(view.mixResult.reason||"");textFormat:Text.PlainText;wrapMode:Text.WordWrap;font.pixelSize:23*view.unit;color:"#68665f"}
            }
            Row {
                id:resultActions;anchors.right:parent.right;anchors.rightMargin:22*view.unit;anchors.verticalCenter:parent.verticalCenter;spacing:14*view.unit
                ArcadeButton {objectName:"useAlchemyResult";visible:view.hasResult;text:"USE RESULT";width:215*view.unit;unit:view.unit;enabled:!view.busy;inputBlocked:view.pendingId.length>0;onClicked:view.useResult()}
                Rectangle {
                    visible:view.hasResult;objectName:"favoriteResult";width:70*view.unit;height:62*view.unit;color:"white";border.color:"#171713";radius:5*view.unit
                    FavoriteStar {anchors.centerIn:parent;width:32*view.unit;height:width;selected:(view.game.favorites||[]).indexOf(view.mixResult.result)>=0}
                    MouseArea {anchors.fill:parent;enabled:!view.waiting;onClicked:view.favorite(view.mixResult.result)}
                }
                Column {
                    visible:view.uncharted&&view.mixResult.status!=="empty";spacing:6*view.unit
                    ArcadeButton {objectName:"alchemyDiscover";text:"DISCOVER WITH AI";width:270*view.unit;unit:view.unit;enabled:!view.busy;inputBlocked:view.pendingId.length>0;onClicked:view.act("alchemy_ai")}
                    Text {anchors.horizontalCenter:parent.horizontalCenter;text:"Online · uses paid API";font.pixelSize:18*view.unit;color:"#68665f"}
                }
            }
        }
        Row {
            width:parent.width;height:62*view.unit;spacing:12*view.unit
            ArcadeButton {objectName:"alchemyOriginFilter";text:view.favoritesOnly?(view.originFilter==="all"?"FAVORITES":view.originFilter==="AI"?"AI FAVORITES":"BUILT-IN FAVORITES"):(view.originFilter==="all"?"ALL TYPES":view.originFilter==="AI"?"AI-CREATED":"BUILT-IN");width:290*view.unit;unit:view.unit;onClicked:view.openPanel("filter")}
            ArcadeButton {objectName:"alchemySort";text:view.sortOrder==="default"?"SORT: DEFAULT":view.sortOrder==="name"?"SORT: A–Z":"SORT: RECENT";width:250*view.unit;unit:view.unit;onClicked:view.openPanel("sort")}
            Rectangle {
                width:workbench.width-564*view.unit;height:parent.height;color:"white";border.color:"#99988d";radius:5*view.unit
                TextComposer {id:search;objectName:"alchemySearch";anchors.fill:parent;anchors.margins:13*view.unit;anchors.rightMargin:clearFilter.visible?105*view.unit:13*view.unit;pixelSize:24*view.unit;placeholder:"Search elements";onEdited:view.filter=text;onSubmitted:view.searchOpen=false;onDismissed:view.searchOpen=false}
                MouseArea {anchors.fill:parent;visible:!view.searchOpen;onClicked:view.openSearch()}
                ArcadeButton {id:clearFilter;objectName:"clearAlchemySearch";visible:!!view.filter;anchors.right:parent.right;anchors.rightMargin:5*view.unit;anchors.verticalCenter:parent.verticalCenter;width:90*view.unit;height:50*view.unit;unit:view.unit;text:"CLEAR";onClicked:view.clearSearch()}
            }
        }
    }
    GridView {
        id:collection;objectName:"alchemyCollection"
        readonly property int columns:width>=1450*view.unit?5:4
        anchors.top:workbench.bottom;anchors.topMargin:22*view.unit;anchors.bottom:searchKeys.visible?searchKeys.top:parent.bottom;anchors.bottomMargin:searchKeys.visible?16*view.unit:0
        width:parent.width;clip:true;model:view.names;cellWidth:width/columns;cellHeight:126*view.unit
        boundsBehavior:Flickable.StopAtBounds;cacheBuffer:500*view.unit
        delegate:Item {
            required property string modelData
            width:collection.cellWidth;height:collection.cellHeight
            Rectangle {
                anchors.fill:parent;anchors.rightMargin:14*view.unit;anchors.bottomMargin:14*view.unit;radius:7*view.unit
                color:view.first===modelData||view.second===modelData?"#e3e2d8":"white";border.color:"#c0bfb5"
                ElementIcon {id:elementImage;name:modelData;kind:view.detail(name).icon||"";width:52*view.unit;height:width;anchors.left:parent.left;anchors.leftMargin:12*view.unit;anchors.verticalCenter:parent.verticalCenter}
                Text {
                    anchors.left:elementImage.right;anchors.leftMargin:10*view.unit;anchors.right:star.left;anchors.rightMargin:8*view.unit;anchors.verticalCenter:parent.verticalCenter
                    text:modelData;textFormat:Text.PlainText;wrapMode:Text.Wrap;maximumLineCount:3;elide:Text.ElideNone
                    font.family:"Noto Serif";font.pixelSize:26*view.unit;fontSizeMode:Text.Fit;minimumPixelSize:19*view.unit;color:"#171713"
                }
                MouseArea {objectName:"element-"+modelData;anchors.fill:parent;anchors.rightMargin:57*view.unit;enabled:!view.waiting;onClicked:view.choose(modelData);onPressAndHold:{view.inspected=modelData;view.openPanel("element")}}
                FavoriteStar {id:star;anchors.right:parent.right;anchors.rightMargin:14*view.unit;anchors.verticalCenter:parent.verticalCenter;width:28*view.unit;height:width;selected:(view.game.favorites||[]).indexOf(modelData)>=0}
                MouseArea {objectName:"star-"+modelData;anchors.right:parent.right;width:57*view.unit;height:parent.height;enabled:!view.waiting;onClicked:view.favorite(modelData)}
            }
        }
        Text {anchors.centerIn:parent;visible:!view.names.length;text:"No elements match these filters.";font.family:"Noto Serif";font.pixelSize:27*view.unit;color:"#68665f"}
    }
    OnScreenKeyboard {
        id:searchKeys;visible:view.searchOpen;anchors.bottom:parent.bottom;width:parent.width;height:440*view.unit;unitScale:view.unit;submitLabel:"DONE"
        onTextRequested:function(value){search.insert(value)}
        onKeyRequested:function(value,ctrl,alt,shift){search.key(value,ctrl,alt,shift)}
        onEditingRequested:function(action){search.edit(action)}
        onSubmitRequested:view.searchOpen=false
        onCancelRequested:view.searchOpen=false
    }
    ArcadeSheet {
        id:library;objectName:"alchemySheet";visible:!!view.panel;anchors.fill:parent;unit:view.unit
        title:view.panel==="recipes"?"Your recipes":view.panel==="goals"?"Discovery goals":view.panel==="filter"?"Collection filter":view.panel==="sort"?"Sort elements":view.panel==="element"?view.inspected:"How to play"
        closeLabel:view.panel==="filter"?"DONE":"BACK TO GAME"
        onDismissed:view.panel=""
        ListView {
            objectName:"alchemyRecipeList";visible:view.panel==="recipes";anchors.fill:parent;clip:true;spacing:14*view.unit;boundsBehavior:Flickable.StopAtBounds;model:view.game.history||[]
            delegate:Rectangle {
                required property var modelData
                required property int index
                width:ListView.view.width;height:112*view.unit;color:"white";border.color:"#c9c8c1";radius:7*view.unit
                ElementIcon {id:recipeIcon;anchors.left:parent.left;anchors.leftMargin:20*view.unit;anchors.verticalCenter:parent.verticalCenter;width:62*view.unit;height:width;name:modelData.result;kind:view.detail(name).icon||""}
                Column {
                    anchors.left:recipeIcon.right;anchors.leftMargin:20*view.unit;anchors.right:loadRecipe.left;anchors.rightMargin:20*view.unit;anchors.verticalCenter:parent.verticalCenter;spacing:5*view.unit
                    Text {width:parent.width;text:modelData.result;textFormat:Text.PlainText;font.family:"Noto Serif";font.pixelSize:30*view.unit;color:"#171713";elide:Text.ElideRight}
                    Text {width:parent.width;text:modelData.a+" + "+modelData.b;textFormat:Text.PlainText;font.pixelSize:23*view.unit;color:"#68665f";elide:Text.ElideRight}
                }
                MouseArea {anchors.fill:parent;enabled:!view.waiting;onClicked:view.loadRecipe(modelData)}
                ArcadeButton {id:loadRecipe;objectName:"recipe-"+index;anchors.right:parent.right;anchors.rightMargin:20*view.unit;anchors.verticalCenter:parent.verticalCenter;text:"USE PAIR";unit:view.unit;width:180*view.unit;enabled:!view.busy;inputBlocked:view.pendingId.length>0;onClicked:view.loadRecipe(modelData)}
            }
            Text {visible:!(view.game.history||[]).length;anchors.centerIn:parent;text:"Your discoveries will appear here.";font.family:"Noto Serif";font.pixelSize:28*view.unit;color:"#68665f"}
        }
        Column {
            id:goalHeader;visible:view.panel==="goals";width:parent.width;spacing:22*view.unit
            Text {width:parent.width;text:(view.game.elements||[]).length+" elements · "+Math.max(0,(view.game.elements||[]).length-4)+" discoveries · "+(view.game.goals||[]).filter(function(g){return g.done}).length+" / "+(view.game.goals||[]).length+" goals";font.family:"Noto Serif";font.pixelSize:28*view.unit;color:"#55554d"}
            Row {spacing:16*view.unit
                Repeater {model:[{id:"collections",label:"COLLECTIONS"},{id:"milestones",label:"MILESTONES"},{id:"find",label:"DISCOVERIES"}]
                    ArcadeButton {required property var modelData;text:modelData.label;width:270*view.unit;unit:view.unit;primary:view.goalSection===modelData.id;onClicked:view.goalSection=modelData.id}
                }
            }
        }
        ListView {
            objectName:"alchemyGoalList";visible:view.panel==="goals";anchors.top:goalHeader.bottom;anchors.topMargin:24*view.unit;anchors.bottom:parent.bottom;width:parent.width;clip:true;spacing:14*view.unit;boundsBehavior:Flickable.StopAtBounds
            model:(view.game.goals||[]).filter(function(g){var section=g.id.indexOf("find-")===0?"find":g.id.indexOf("discover-")===0||g.id.indexOf("ai-")===0||g.id.indexOf("builtin-")===0?"milestones":"collections";return section===view.goalSection})
            onModelChanged:positionViewAtBeginning()
            delegate:Rectangle {
                required property var modelData
                width:ListView.view.width;height:126*view.unit;color:modelData.done?"#e3e2d8":"white";border.color:"#c9c8c1";radius:8*view.unit
                Column {anchors.left:parent.left;anchors.leftMargin:24*view.unit;anchors.right:goalProgress.left;anchors.rightMargin:20*view.unit;anchors.verticalCenter:parent.verticalCenter;spacing:8*view.unit
                    Text {width:parent.width;text:modelData.title;textFormat:Text.PlainText;font.family:"Noto Serif";font.pixelSize:30*view.unit;color:"#171713"}
                    Text {width:parent.width;text:modelData.hint;textFormat:Text.PlainText;font.pixelSize:22*view.unit;wrapMode:Text.WordWrap;color:"#68665f"}
                }
                Text {id:goalProgress;anchors.right:parent.right;anchors.rightMargin:28*view.unit;anchors.verticalCenter:parent.verticalCenter;text:modelData.done?"COMPLETE":modelData.current+" / "+modelData.target;font.pixelSize:23*view.unit;color:"#68665f"}
            }
        }
        Column {
            visible:view.panel==="filter";width:parent.width;spacing:28*view.unit
            Text {text:"Origin";font.family:"Noto Serif";font.pixelSize:30*view.unit}
            Row {spacing:18*view.unit
                Repeater {model:[{id:"all",label:"ALL TYPES"},{id:"builtin",label:"BUILT-IN"},{id:"AI",label:"AI-CREATED"}]
                    ArcadeButton {required property var modelData;objectName:"origin-"+modelData.id;text:modelData.label;width:280*view.unit;unit:view.unit;primary:view.originFilter===modelData.id;onClicked:view.originFilter=modelData.id}
                }
            }
            ArcadeButton {objectName:"filter-favorites";text:"FAVORITES ONLY";width:280*view.unit;unit:view.unit;primary:view.favoritesOnly;onClicked:view.favoritesOnly=!view.favoritesOnly}
        }
        Column {
            visible:view.panel==="sort";width:parent.width;spacing:28*view.unit
            Row {spacing:18*view.unit
                Repeater {model:[{id:"default",label:"DEFAULT"},{id:"recent",label:"RECENT"},{id:"name",label:"A–Z"}]
                    ArcadeButton {required property var modelData;objectName:"sort-"+modelData.id;text:modelData.label;width:280*view.unit;unit:view.unit;primary:view.sortOrder===modelData.id;onClicked:{view.sortOrder=modelData.id;view.panel=""}}
                }
            }
            Text {width:parent.width;text:"Recent means last used in a mix or created. Default puts favorites first, with each group in recent order.";wrapMode:Text.WordWrap;font.pixelSize:25*view.unit;color:"#68665f"}
        }
        Column {
            visible:view.panel==="element";width:parent.width;spacing:30*view.unit
            ElementIcon {name:view.inspected;kind:view.detail(name).icon||"";width:120*view.unit;height:width}
            Text {width:parent.width;text:view.detail(view.inspected).origin==="AI"?"AI-CREATED":"BUILT-IN";font.pixelSize:20*view.unit;font.letterSpacing:2*view.unit;color:"#68665f"}
            Text {objectName:"elementDescription";width:Math.min(parent.width,1150*view.unit);text:view.detail(view.inspected).description||"A discovery from your collection.";textFormat:Text.PlainText;wrapMode:Text.WordWrap;font.family:"Noto Serif";font.pixelSize:34*view.unit;color:"#171713"}
            ArcadeButton {text:"USE ELEMENT";width:280*view.unit;unit:view.unit;enabled:!view.waiting;onClicked:{view.choose(view.inspected);view.panel=""}}
        }
        Flickable {
            visible:view.panel==="help";anchors.fill:parent;contentWidth:width;contentHeight:guide.height;clip:true;boundsBehavior:Flickable.StopAtBounds
            Column {
                id:guide;width:Math.min(parent.width,1150*view.unit);spacing:32*view.unit
                Repeater {
                    model:[
                        {title:"Make something new",body:"Tap two elements, then MIX. You can use the same element twice. Tap either ingredient slot to replace just that ingredient."},
                        {title:"Keep the chain going",body:"USE RESULT puts your discovery in the first slot. Pick a second element and mix again. Stars keep your favorite ingredients close."},
                        {title:"Get to know a discovery",body:"Hold an element or a filled ingredient slot to read its short explanation. New results show their explanation right away. Recipes are playful connections, not instructions for real chemistry."},
                        {title:"Find your way back",body:"ALL TYPES opens origin and favorites filters. SORT offers Default (favorites first, recent within each group), Recent (last mixed or created), or A–Z. RECIPES lets you reuse a pair. GOALS tracks milestones and themed collections."},
                        {title:"Your choice of AI",body:"MIX uses saved and built-in recipes first. By default, an uncharted pair offers DISCOVER WITH AI. Enable AUTO AI in AI SETTINGS to send that paid request with MIX instead. Some pairs have no good discovery; those answers are remembered offline too."}
                    ]
                    Column {
                        required property var modelData;width:guide.width;spacing:10*view.unit
                        Text {width:parent.width;text:modelData.title;font.family:"Noto Serif";font.pixelSize:30*view.unit;font.bold:true;color:"#171713"}
                        Text {width:parent.width;text:modelData.body;wrapMode:Text.WordWrap;font.pixelSize:25*view.unit;lineHeight:1.2;color:"#33332c"}
                    }
                }
            }
        }
    }
}
