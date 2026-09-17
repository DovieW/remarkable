pragma Singleton
import QtQuick 2.15
QtObject {
    property var launches:[]
    function launchApplication(id,args,env,windowed){launches=launches.concat([id])}
}
