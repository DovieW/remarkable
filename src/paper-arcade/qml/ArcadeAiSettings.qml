// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick 2.15
Rectangle {
    id:view;color:"#f6f5f0";objectName:"arcadeSettings"
    property real unit:1
    property var state:({})
    property bool alchemyPage:true
    property bool promptOpen:false
    property bool lastPrompt:false
    readonly property var settings:state.settings||({})
    signal command(var value)
    signal dismissed
    function update(key,value){var next={op:"settings",model:settings.model||"gpt-5.6-luna",tier:settings.tier||"fast"};next[key]=value;command(next)}
    onVisibleChanged:if(!visible)promptOpen=false
    MouseArea {anchors.fill:parent}
    ArcadeSheet {
        anchors.fill:parent;anchors.margins:40*view.unit;unit:view.unit;title:"AI settings";onDismissed:view.dismissed()
        Flickable {
            anchors.fill:parent;clip:true;contentWidth:width;contentHeight:settingsColumn.height;boundsBehavior:Flickable.StopAtBounds
            Column {
                id:settingsColumn;width:parent.width;spacing:28*view.unit
                Text {text:"Model";font.family:"Noto Serif";font.pixelSize:30*view.unit}
                Row {
                    spacing:18*view.unit
                    Repeater {model:["gpt-5.6-luna","gpt-5.6-terra","gpt-5.6-sol"];ArcadeButton {required property string modelData;text:modelData;width:330*view.unit;unit:view.unit;primary:view.settings.model===modelData;enabled:!view.state.busy&&view.state.writable!==false;onClicked:view.update("model",modelData)}}
                }
                Row {
                    spacing:18*view.unit
                    ArcadeButton {text:"NORMAL";width:250*view.unit;unit:view.unit;primary:view.settings.tier==="auto";enabled:!view.state.busy&&view.state.writable!==false;onClicked:view.update("tier","auto")}
                    ArcadeButton {text:"FAST / PRIORITY";width:300*view.unit;unit:view.unit;primary:view.settings.tier==="fast";enabled:!view.state.busy&&view.state.writable!==false;onClicked:view.update("tier","fast")}
                }
                Rectangle {width:parent.width;height:1*view.unit;color:"#c9c8c1"}
                Text {text:"Reasoning";font.family:"Noto Serif";font.pixelSize:30*view.unit}
                Row {spacing:18*view.unit
                    Repeater {model:["low","medium","high"]
                        ArcadeButton {required property string modelData;objectName:"reasoning-"+modelData;text:modelData.toUpperCase();width:240*view.unit;unit:view.unit;primary:(view.settings.reasoning||"high")===modelData;enabled:!view.state.busy&&view.state.writable!==false;onClicked:view.update("reasoning",modelData)}
                    }
                }
                Text {text:"Higher reasoning can take longer and use more API tokens.";font.pixelSize:23*view.unit;color:"#68665f"}
                Text {visible:view.alchemyPage;text:"Uncharted mixes";font.family:"Noto Serif";font.pixelSize:30*view.unit}
                Row {
                    visible:view.alchemyPage;spacing:18*view.unit
                    ArcadeButton {objectName:"autoAiOff";text:"ASK FIRST";width:250*view.unit;unit:view.unit;primary:!view.settings.alchemyAutoAi;enabled:!view.state.busy&&view.state.writable!==false;onClicked:view.update("alchemyAutoAi",false)}
                    ArcadeButton {objectName:"autoAiOn";text:"AUTO AI";width:250*view.unit;unit:view.unit;primary:!!view.settings.alchemyAutoAi;enabled:!view.state.busy&&view.state.writable!==false;onClicked:view.update("alchemyAutoAi",true)}
                }
                Text {visible:view.alchemyPage;width:Math.min(parent.width,1200*view.unit);wrapMode:Text.WordWrap;text:"AUTO AI lets MIX send one paid request when no saved or built-in recipe exists. Known recipes and remembered no-results stay offline.";font.pixelSize:25*view.unit;color:"#55554d"}
                Row {
                    visible:view.alchemyPage;spacing:18*view.unit
                    ArcadeButton {objectName:"showAlchemyPrompt";text:"VIEW PROMPT";width:280*view.unit;unit:view.unit;onClicked:{view.lastPrompt=false;view.promptOpen=true}}
                    ArcadeButton {objectName:"showLastAlchemyPrompt";text:"LAST REQUEST";width:280*view.unit;unit:view.unit;enabled:!!view.state.lastAlchemyRequest;onClicked:{view.lastPrompt=true;view.promptOpen=true}}
                }
                Text {width:Math.min(parent.width,1200*view.unit);wrapMode:Text.WordWrap;text:"AI uses the existing key and may incur API charges. These settings apply only to Arcade. No tablet documents or Inkling history are sent.";font.pixelSize:23*view.unit;color:"#68665f"}
                Text {width:parent.width;wrapMode:Text.WordWrap;text:"GPL-2.0-or-later · Credits and licenses are included in the app bundle.";font.pixelSize:20*view.unit;color:"#68665f"}
            }
        }
    }
    ArcadeSheet {
        objectName:"alchemyPromptSheet";visible:view.promptOpen;anchors.fill:parent;anchors.margins:40*view.unit;unit:view.unit
        title:view.lastPrompt?"Last Alchemy request (this session)":"Alchemy prompt";closeLabel:"BACK TO SETTINGS";onDismissed:view.promptOpen=false
        Flickable {
            anchors.fill:parent;contentWidth:width;contentHeight:promptText.height;clip:true;boundsBehavior:Flickable.StopAtBounds
            Text {id:promptText;objectName:"alchemyPromptText";width:parent.width;textFormat:Text.PlainText;wrapMode:Text.Wrap;font.pixelSize:25*view.unit;lineHeight:1.25;color:"#171713";text:view.lastPrompt?(view.state.lastAlchemyRequest||""):(view.state.alchemyPrompt||"")+"\n\nEach request also includes the two ingredient names and definitions, plus your discovered names. LAST REQUEST shows the exact instructions and input after a request is prepared. No key is included."}
        }
    }
}
