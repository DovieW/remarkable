// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15
Item {
    id:view;objectName:"alchemyView"
    property var game:({})
    property var receipt:({})
    property real unit:1
    property bool busy:false
    property string first:""
    property string second:""
    property int activeSlot:0
    property string filter:""
    property string collectionMode:"all"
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
    function pair(a,b){return [a.toLowerCase(),b.toLowerCase()].sort().join("|")}
    function choose(name){
        if(waiting)return
        if(activeSlot===0){first=name;activeSlot=1}else second=name
    }
    function clearPair(){first="";second="";activeSlot=0}
    function useResult(){first=mixResult.result;second="";activeSlot=1}
    function act(op){
        if(waiting||!first||!second)return
        if(op==="alchemy_ai"&&!uncharted)return
        pendingId="alchemy-"+Date.now()+"-"+(++sequence)
        command({op:op,a:first,b:second,id:pendingId})
    }
    function loadRecipe(row){if(waiting)return;first=row.a;second=row.b;activeSlot=1;panel=""}
    function favorite(name){if(!waiting)command({op:"favorite",name:name})}
    function refreshCollection(){
        if(!collection)return
        var key=collectionMode+"|"+filter.toLowerCase(),previous=names
        var positions=Object.assign({},scrollPositions)
        positions[collectionKey]=collection.contentY
        scrollPositions=positions
        var items=(game.elements||[]).slice()
        if(collectionMode==="recent")items.reverse()
        else items.sort(function(a,b){return a.localeCompare(b)})
        items=items.filter(function(name){
            return name.toLowerCase().indexOf(filter.toLowerCase())>=0&&
                (collectionMode!=="favorites"||(game.favorites||[]).indexOf(name)>=0)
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
    onCollectionModeChanged:refreshCollection()
    onReceiptChanged:if(receipt.id===pendingId&&receipt.status!=="pending")pendingId=""
    onVisibleChanged:if(!visible)searchOpen=false
    Component.onCompleted:refreshCollection()
    Column {
        id:workbench;width:parent.width;spacing:18*view.unit
        Row {
            width:parent.width;height:62*view.unit;spacing:14*view.unit
            Text {width:parent.width-620*view.unit;height:parent.height;verticalAlignment:Text.AlignVCenter;text:(view.game.elements||[]).length+" elements";font.family:"Noto Serif";font.pixelSize:30*view.unit;color:"#171713"}
            ArcadeButton {objectName:"alchemyRecipes";text:"RECIPES";width:190*view.unit;unit:view.unit;onClicked:{view.searchOpen=false;view.panel="recipes"}}
            ArcadeButton {objectName:"alchemyGoals";text:"GOALS";width:175*view.unit;unit:view.unit;onClicked:{view.searchOpen=false;view.panel="goals"}}
            ArcadeButton {objectName:"alchemyHelp";text:"HOW TO PLAY";width:213*view.unit;unit:view.unit;onClicked:{view.searchOpen=false;view.panel="help"}}
        }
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
                    ElementIcon {id:slotIcon;name:parent.ingredient;anchors.left:parent.left;anchors.leftMargin:22*view.unit;anchors.verticalCenter:parent.verticalCenter;width:66*view.unit;height:width}
                    Text {
                        anchors.left:slotIcon.right;anchors.leftMargin:18*view.unit;anchors.right:parent.right;anchors.rightMargin:18*view.unit;anchors.verticalCenter:parent.verticalCenter
                        text:parent.ingredient||(index===0?"First element":"Second element");textFormat:Text.PlainText;wrapMode:Text.Wrap;maximumLineCount:2
                        font.family:"Noto Serif";font.pixelSize:30*view.unit;fontSizeMode:Text.Fit;minimumPixelSize:22*view.unit;color:parent.ingredient?"#171713":"#68665f"
                    }
                    Rectangle {anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom;anchors.margins:10*view.unit;height:3*view.unit;color:"#171713";visible:view.activeSlot===index}
                    MouseArea {anchors.fill:parent;enabled:!view.waiting;onClicked:view.activeSlot=index}
                }
            }
            ArcadeButton {objectName:"alchemyMix";text:"MIX";width:176*view.unit;height:parent.height;primary:true;unit:view.unit;enabled:!view.busy&&!!view.first&&!!view.second;inputBlocked:view.pendingId.length>0;onClicked:view.act("mix")}
            ArcadeButton {objectName:"clearPair";text:"CLEAR";width:108*view.unit;height:parent.height;unit:view.unit;enabled:!view.busy&&(!!view.first||!!view.second);inputBlocked:view.pendingId.length>0;onClicked:view.clearPair()}
        }
        Rectangle {
            objectName:"alchemyResult"
            visible:!view.searchOpen&&(view.hasResult||view.uncharted);width:parent.width;height:visible?150*view.unit:0
            radius:8*view.unit;color:"#e8e7dd";border.color:"#c9c8c1"
            ElementIcon {id:resultIcon;visible:view.hasResult;name:view.mixResult.result||"";anchors.left:parent.left;anchors.leftMargin:22*view.unit;anchors.verticalCenter:parent.verticalCenter;width:90*view.unit;height:width}
            Column {
                anchors.left:parent.left;anchors.leftMargin:(view.hasResult?135:24)*view.unit;anchors.right:resultActions.left;anchors.rightMargin:24*view.unit;anchors.verticalCenter:parent.verticalCenter;spacing:7*view.unit
                Row {
                    spacing:16*view.unit
                    Text {text:view.hasResult?"DISCOVERY":"UNCHARTED";font.pixelSize:17*view.unit;font.letterSpacing:2*view.unit;color:"#68665f"}
                    Text {objectName:"alchemyNew";visible:view.hasResult&&!!view.mixResult.new;text:"NEW";font.pixelSize:17*view.unit;font.bold:true;color:"#171713"}
                }
                Text {width:parent.width;text:view.hasResult?view.mixResult.result:view.mixResult.status==="empty"?"No discovery this time.":"No offline recipe for this pair.";textFormat:Text.PlainText;wrapMode:Text.Wrap;font.family:"Noto Serif";font.pixelSize:32*view.unit;color:"#171713"}
                Text {visible:view.hasResult;width:parent.width;text:(view.mixResult.a||"")+" + "+(view.mixResult.b||"");textFormat:Text.PlainText;elide:Text.ElideRight;font.pixelSize:20*view.unit;color:"#68665f"}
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
                    visible:view.uncharted;spacing:6*view.unit
                    ArcadeButton {objectName:"alchemyDiscover";text:"DISCOVER WITH AI";width:270*view.unit;unit:view.unit;enabled:!view.busy;inputBlocked:view.pendingId.length>0;onClicked:view.act("alchemy_ai")}
                    Text {anchors.horizontalCenter:parent.horizontalCenter;text:"Online · uses paid API";font.pixelSize:18*view.unit;color:"#68665f"}
                }
            }
        }
        Row {
            width:parent.width;height:62*view.unit;spacing:12*view.unit
            Repeater {
                model:[{id:"all",label:"ALL"},{id:"favorites",label:"FAVORITES"},{id:"recent",label:"RECENT"}]
                ArcadeButton {required property var modelData;objectName:"filter-"+modelData.id;text:modelData.label;width:(modelData.id==="favorites"?210:150)*view.unit;unit:view.unit;primary:view.collectionMode===modelData.id;onClicked:view.collectionMode=modelData.id}
            }
            Rectangle {
                width:workbench.width-546*view.unit;height:parent.height;color:"white";border.color:"#99988d";radius:5*view.unit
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
                ElementIcon {id:elementImage;name:modelData;width:52*view.unit;height:width;anchors.left:parent.left;anchors.leftMargin:12*view.unit;anchors.verticalCenter:parent.verticalCenter}
                Text {
                    anchors.left:elementImage.right;anchors.leftMargin:10*view.unit;anchors.right:star.left;anchors.rightMargin:8*view.unit;anchors.verticalCenter:parent.verticalCenter
                    text:modelData;textFormat:Text.PlainText;wrapMode:Text.Wrap;maximumLineCount:3;elide:Text.ElideNone
                    font.family:"Noto Serif";font.pixelSize:26*view.unit;fontSizeMode:Text.Fit;minimumPixelSize:19*view.unit;color:"#171713"
                }
                MouseArea {objectName:"element-"+modelData;anchors.fill:parent;anchors.rightMargin:57*view.unit;enabled:!view.waiting;onClicked:view.choose(modelData)}
                FavoriteStar {id:star;anchors.right:parent.right;anchors.rightMargin:14*view.unit;anchors.verticalCenter:parent.verticalCenter;width:28*view.unit;height:width;selected:(view.game.favorites||[]).indexOf(modelData)>=0}
                MouseArea {objectName:"star-"+modelData;anchors.right:parent.right;width:57*view.unit;height:parent.height;enabled:!view.waiting;onClicked:view.favorite(modelData)}
            }
        }
        Text {anchors.centerIn:parent;visible:!view.names.length;text:view.filter?"No matching elements.":view.collectionMode==="favorites"?"Star an element to keep it here.":"No elements yet.";font.family:"Noto Serif";font.pixelSize:27*view.unit;color:"#68665f"}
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
        title:view.panel==="recipes"?"Your recipes":view.panel==="goals"?"Discovery goals":"How to play"
        onDismissed:view.panel=""
        ListView {
            objectName:"alchemyRecipeList";visible:view.panel==="recipes";anchors.fill:parent;clip:true;spacing:14*view.unit;boundsBehavior:Flickable.StopAtBounds;model:view.game.history||[]
            delegate:Rectangle {
                required property var modelData
                required property int index
                width:ListView.view.width;height:112*view.unit;color:"white";border.color:"#c9c8c1";radius:7*view.unit
                ElementIcon {id:recipeIcon;anchors.left:parent.left;anchors.leftMargin:20*view.unit;anchors.verticalCenter:parent.verticalCenter;width:62*view.unit;height:width;name:modelData.result}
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
            visible:view.panel==="goals";width:parent.width;spacing:18*view.unit
            Repeater {
                model:view.game.challenges||[]
                Rectangle {
                    required property string modelData
                    readonly property bool found:(view.game.elements||[]).indexOf(modelData)>=0
                    width:parent.width;height:118*view.unit;color:found?"#e3e2d8":"white";border.color:"#c9c8c1";radius:8*view.unit
                    ElementIcon {id:goalIcon;anchors.left:parent.left;anchors.leftMargin:24*view.unit;anchors.verticalCenter:parent.verticalCenter;width:64*view.unit;height:width;name:modelData}
                    Text {anchors.left:goalIcon.right;anchors.leftMargin:24*view.unit;anchors.verticalCenter:parent.verticalCenter;text:modelData;font.family:"Noto Serif";font.pixelSize:31*view.unit;color:"#171713"}
                    Text {anchors.right:parent.right;anchors.rightMargin:28*view.unit;anchors.verticalCenter:parent.verticalCenter;text:parent.found?"DISCOVERED":"UNDISCOVERED";font.pixelSize:20*view.unit;color:"#68665f"}
                }
            }
        }
        Flickable {
            visible:view.panel==="help";anchors.fill:parent;contentWidth:width;contentHeight:guide.height;clip:true;boundsBehavior:Flickable.StopAtBounds
            Column {
                id:guide;width:Math.min(parent.width,1150*view.unit);spacing:32*view.unit
                Repeater {
                    model:[
                        {title:"Make something new",body:"Tap two elements, then MIX. You can use the same element twice. Tap either ingredient slot to replace just that ingredient."},
                        {title:"Keep the chain going",body:"USE RESULT puts your discovery in the first slot. Pick a second element and mix again. Stars keep your favorite ingredients close."},
                        {title:"Find your way back",body:"Search your collection, browse recent discoveries, or open RECIPES to reuse a pair you have already made. GOALS offers five things to work toward."},
                        {title:"Offline first",body:"MIX checks the built-in recipes and your saved AI discoveries without going online. Only an uncharted pair offers DISCOVER WITH AI. That button makes one paid API request; nothing is sent automatically. AI results are saved for future offline mixes."}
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
