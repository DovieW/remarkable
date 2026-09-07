import QtQuick 2.15
Item {
    property string applicationID: ""
    property var sent: []
    signal messageReceived(int type, string contents)
    function sendMessage(type,contents){sent.push({type:type,contents:contents})}
    function terminate(){}
}
