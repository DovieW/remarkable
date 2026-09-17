// Tests the real AppLoad loop against a fake AI worker and an isolated save.
#include <QCoreApplication>
#include <QTemporaryDir>
#include <QProcess>
#include <QProcessEnvironment>
#include <QJsonDocument>
#include <QJsonObject>
#include <QJsonArray>
#include <QFile>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>
#include <cassert>
#include <cstring>
#include <cstdio>
struct Header{quint32 type,length;};
class Session {
    QProcess process;int listener=-1,fd=-1;
public:
    Session(const QString &directory,int serial) {
        auto addressBytes=(directory+QString("/control-%1.sock").arg(serial)).toLocal8Bit();
        listener=socket(AF_UNIX,SOCK_SEQPACKET,0);assert(listener>=0);
        sockaddr_un address{};address.sun_family=AF_UNIX;std::strcpy(address.sun_path,addressBytes.constData());
        assert(!bind(listener,reinterpret_cast<sockaddr *>(&address),sizeof(address)));assert(!listen(listener,1));
        auto env=QProcessEnvironment::systemEnvironment();env.insert("ARCADE_TEST_DIRECTORY",directory);process.setProcessEnvironment(env);
        process.start("build/arcade-qa/backend-test",{QString::fromLocal8Bit(addressBytes)});assert(process.waitForStarted());
        fd=accept(listener,nullptr,nullptr);assert(fd>=0);timeval timeout{4,0};assert(!setsockopt(fd,SOL_SOCKET,SO_RCVTIMEO,&timeout,sizeof(timeout)));
    }
    QJsonObject receive() {
        Header h{};assert(recv(fd,&h,sizeof(h),0)==sizeof(h));assert(h.type==101&&h.length<4*1024*1024);
        QByteArray data(int(h.length),0);assert(recv(fd,data.data(),h.length,0)==h.length);
        return QJsonDocument::fromJson(data).object();
    }
    void send(const QJsonObject &command) {
        auto data=QJsonDocument(command).toJson(QJsonDocument::Compact);Header h{1,quint32(data.size())};
        assert(::send(fd,&h,sizeof(h),MSG_NOSIGNAL)==sizeof(h));assert(::send(fd,data.data(),size_t(data.size()),MSG_NOSIGNAL)==data.size());
    }
    QJsonObject command(const QJsonObject &c){send(c);return receive();}
    QJsonObject completed(){auto s=receive();while(s["busy"].toBool())s=receive();return s;}
    void stop(){Header h{UINT32_MAX,0};assert(::send(fd,&h,sizeof(h),MSG_NOSIGNAL)==sizeof(h));assert(process.waitForFinished(4000));assert(process.exitCode()==0);close(fd);close(listener);fd=listener=-1;}
    ~Session(){if(fd>=0)stop();}
};
int main(int argc,char **argv) {
    QCoreApplication application(argc,argv);QTemporaryDir directory("/tmp/arcade-ipc.XXXXXX");assert(directory.isValid());
    auto draft=[](QString text,int revision){return QJsonObject{{"op","outwit_draft"},{"scenario","merchant"},{"text",text},{"revision",revision}};};
    auto turn=[](QString id,QString text,int revision,int n){return QJsonObject{{"op","outwit_turn"},{"id",id},{"scenario","merchant"},{"turn",n},{"text",text},{"revision",revision}};};
    Session live(directory.path(),1);auto s=live.receive();assert(s["writable"].toBool());
    const auto originalGames=s["gameData"];
    for(auto id:{"solitaire","conquest","solitaire"}) {
        s=live.command({{"op","open_app"},{"app",id},{"id","open-test"}});
        assert(s["receipt"].toObject()["status"]=="done"&&s["quietUpdate"].toBool());
    }
    assert(s["recentlyOpened"].toArray()==QJsonArray({"solitaire","conquest"})&&s["gameData"]==originalGames);
    s=live.command({{"op","open_app"},{"app","unknown"},{"id","open-invalid"}});
    assert(s["receipt"].toObject()["status"]=="error"&&s["recentlyOpened"].toArray()==QJsonArray({"solitaire","conquest"}));
    if(!s["inklingAvailable"].toBool()) {
        s=live.command({{"op","open_app"},{"app","inkling"},{"id","open-missing"}});
        assert(s["receipt"].toObject()["status"]=="error"&&s["recentlyOpened"].toArray()==QJsonArray({"solitaire","conquest"}));
    }
    s=live.command({{"op","mix"},{"a","Fire"},{"b","Water"}});assert(s["quietUpdate"].toBool()&&s["receipt"].toObject()["status"]=="done");
    s=live.command({{"op","favorite"},{"name","Fire"}});assert(s["quietUpdate"].toBool());
    // Auto AI is off until opted in. One MIX produces one acknowledged request.
    s=live.command({{"op","mix"},{"a","Air"},{"b","Air"},{"id","manual-mix"}});
    assert(!s["busy"].toBool()&&s["alchemy"].toObject()["last_mix"].toObject()["status"]=="unknown");
    s=live.command({{"op","settings"},{"model","gpt-5.6-luna"},{"tier","fast"},{"reasoning","high"},{"alchemyAutoAi",true}});
    s=live.command({{"op","mix"},{"a","Air"},{"b","Air"},{"id","auto-mix"}});
    assert(s["busy"].toBool()&&s["receipt"].toObject()["id"]=="auto-mix"&&!s["lastAlchemyRequest"].toString().isEmpty());
    s=live.completed();assert(s["receipt"].toObject()["status"]=="done"&&s["alchemy"].toObject()["elements"].toArray().contains("Echo"));
    s=live.command({{"op","mix"},{"a","Air"},{"b","Air"}});assert(!s["busy"].toBool());
    s=live.command({{"op","mix"},{"a","Earth"},{"b","Earth"}});assert(s["busy"].toBool());
    s=live.completed();assert(s["alchemy"].toObject()["last_mix"].toObject()["status"]=="empty"&&s["receipt"].toObject()["status"]=="done");
    s=live.command({{"op","mix"},{"a","Earth"},{"b","Earth"}});assert(!s["busy"].toBool()&&s["alchemy"].toObject()["last_mix"].toObject()["status"]=="empty");
    s=live.command({{"op","mix"},{"a","Water"},{"b","Water"}});assert(!s["busy"].toBool()&&s["alchemy"].toObject()["last_mix"].toObject()["result"]=="Lake");
    s=live.command({{"op","order"},{"from",0},{"to",3},{"ships",1}});assert(s["quietUpdate"].toBool()&&s["receipt"].toObject()["status"]=="done");
    s=live.command({{"op","cancel_order"},{"index",0}});assert(s["quietUpdate"].toBool());
    s=live.command({{"op","cancel_order"},{"index",99}});assert(!s["quietUpdate"].toBool()&&s["receipt"].toObject()["status"]=="error");
    s=live.command({{"op","end_turn"}});assert(!s["quietUpdate"].toBool());
    s=live.command(draft("Inspect voucher",1));assert(s["drafts"].toObject()["merchant"].toObject()["text"]=="Inspect voucher");
    s=live.command(turn("one","Inspect voucher",1,0));assert(s["busy"].toBool());
    s=live.command(draft("Next draft",2));assert(s["busy"].toBool());assert(s["receipt"].toObject()["id"]=="one");assert(s["quietUpdate"].toBool());
    s=live.completed();assert(s["receipt"].toObject()["status"]=="done");assert(s["outwit"].toObject()["turn"]==1);
    assert(s["drafts"].toObject()["merchant"].toObject()["text"]=="Next draft");
    auto log=s["outwit"].toObject()["log"].toArray();assert(log.last().toObject()["event"]=="clue");
    live.command(draft("[fail]",3));live.command(turn("two","[fail]",3,1));s=live.completed();
    assert(s["receipt"].toObject()["status"]=="error"&&s["outwit"].toObject()["turn"]==1);
    assert(s["drafts"].toObject()["merchant"].toObject()["text"]=="[fail]");
    live.command(draft("Cancel this request",4));live.command(turn("three","Cancel this request",4,1));
    live.command({{"op","cancel_ai"}});s=live.completed();
    assert(s["receipt"].toObject()["status"]=="cancelled"&&s["outwit"].toObject()["turn"]==1);
    assert(s["drafts"].toObject()["merchant"].toObject()["text"]=="Cancel this request");
    live.command(draft("Draft survives closing",5));live.stop();
    Session reopened(directory.path(),2);s=reopened.receive();assert(s["outwit"].toObject()["turn"]==1);
    assert(s["settings"].toObject()["alchemyAutoAi"]==true&&s["settings"].toObject()["reasoning"]=="high");
    s=reopened.command({{"op","mix"},{"a","Earth"},{"b","Earth"}});assert(!s["busy"].toBool()&&s["alchemy"].toObject()["last_mix"].toObject()["status"]=="empty");
    assert(s["recentlyOpened"].toArray()==QJsonArray({"solitaire","conquest"}));
    assert(s["drafts"].toObject()["merchant"].toObject()["text"]=="Draft survives closing");
    const QJsonValue classic=s["scenarios"].toObject().value("merchant");
    for(auto scene:{"signal","briar","broadcast"}) {
        s=reopened.command({{"op","outwit_select"},{"scenario",scene}});assert(s["receipt"].toObject()["status"]=="done");
        QJsonObject storyDraft{{"op","outwit_draft"},{"scenario",scene},{"text","Tell me what happened."},{"revision",7}};
        reopened.command(storyDraft);
        reopened.command({{"op","outwit_turn"},{"scenario",scene},{"turn",0},{"id","story-"+QString(scene)},{"text","Tell me what happened."},{"revision",7}});
        storyDraft["text"]="Another question while waiting.";storyDraft["revision"]=8;
        s=reopened.command(storyDraft);assert(s["busy"].toBool()&&s["quietUpdate"].toBool());
        s=reopened.completed();assert(s["receipt"].toObject()["status"]=="done"&&s["noticeKind"]=="info");
        assert(s["outwit"].toObject()["turn"]==1&&s["drafts"].toObject()[scene].toObject()["revision"]==8);
        assert(s["scenarios"].toObject()["merchant"]==classic);
    }
    reopened.stop();
    Session stories(directory.path(),4);s=stories.receive();assert(s["outwit"].toObject()["turn"]==1&&s["writable"].toBool());
    assert(s["scenarios"].toObject().size()==4&&s["scenarios"].toObject()["merchant"]==classic);stories.stop();
    Session offline(directory.path(),5);s=offline.receive();const auto existing=s["scenarios"];
    auto action=[&](QString game,QString op,QJsonObject args){args["op"]=game+"_"+op;args["revision"]=s["gameData"].toObject()[game].toObject()["revision"];s=offline.command(args);assert(s["receipt"].toObject()["status"]=="done"&&s["writable"].toBool()&&!s["busy"].toBool());};
    action("hollowkeep","new",{{"seed",42},{"starter","shade"},{"difficulty","relaxed"}});
    action("ironbound","new",{{"seed",42},{"difficulty","standard"}});
    action("hearthlands","new",{{"seed",42}});
    auto landscape=s["gameData"].toObject()["hearthlands"].toObject();int cell=-1;
    for(int i=0;i<landscape["cells"].toArray().size();i++)if(landscape["cells"].toArray()[i].toObject()["legal"].toBool()){cell=i;break;}
    assert(cell>=0);action("hearthlands","place",{{"cell",cell},{"slot",0},{"rotation",2}});assert(s["quietUpdate"].toBool());
    const auto placed=s["hearthlands"];
    s=offline.command({{"op","hearthlands_place"},{"cell",cell},{"slot",0},{"rotation",2},{"revision",1}});assert(s["receipt"].toObject()["status"]=="error"&&s["hearthlands"]==placed);
    auto squad=s["gameData"].toObject()["ironbound"].toObject();int destination=squad["mechs"].toArray()[0].toObject()["moves"].toArray()[0].toInt();
    action("ironbound","move",{{"unit",0},{"target",destination}});assert(s["quietUpdate"].toBool());action("ironbound","undo",{});assert(s["scenarios"]==existing);
    action("solitaire","new",{{"seed",42},{"draw",3}});action("solitaire","draw",{});assert(s["quietUpdate"].toBool());
    auto solitaire=s["gameData"].toObject()["solitaire"].toObject();assert(solitaire["waste"].toArray().size()==3&&!solitaire.contains("history"));
    s=offline.command({{"op","solitaire_draw"},{"revision",1}});assert(s["receipt"].toObject()["status"]=="error"&&s["gameData"].toObject()["solitaire"]==solitaire);
    action("mahjong","new",{{"seed",42}});auto tiles=s["gameData"].toObject()["mahjong"].toObject()["tiles"].toArray();int first=-1,second=-1;
    for(int a=0;a<144&&first<0;a++)if(tiles[a].toObject()["free"].toBool())for(int b=a+1;b<144;b++)if(tiles[b].toObject()["free"].toBool()){
        int x=tiles[a].toObject()["face"].toInt(),y=tiles[b].toObject()["face"].toInt();if(x==y||(x>=34&&x<38&&y>=34&&y<38)||(x>=38&&y>=38)){first=a;second=b;break;}
    }
    assert(first>=0);action("mahjong","pair",{{"a",first},{"b",second}});assert(s["quietUpdate"].toBool());action("mahjong","undo",{});
    action("yahtzee","new",{{"seed",42}});action("yahtzee","roll",{});action("yahtzee","hold",{{"die",0}});action("yahtzee","score",{{"category",12}});action("yahtzee","undo",{});
    assert(s["gameData"].toObject()["yahtzee"].toObject()["held"].toArray()[0].toBool()&&s["scenarios"]==existing);
    auto newGames=s["gameData"].toObject();offline.stop();
    Session resumedGames(directory.path(),6);s=resumedGames.receive();assert(s["version"]==4&&s["hearthlands"]==placed&&s["scenarios"]==existing);assert(s["gameData"].toObject()["hollowkeep"].toObject()["starter"]=="shade");
    for(auto key:{"solitaire","mahjong","yahtzee"})assert(s["gameData"].toObject()[key]==newGames[key]);
    s=resumedGames.command({{"op","tech_origins_start"},{"story","car"},{"chapter",0},{"seed",27},{"revision",0}});
    assert(s["receipt"].toObject()["status"]=="done");
    auto origins=s["gameData"].toObject()["techOrigins"].toObject();
    auto originSession=origins["record"].toObject()["session"].toObject();
    QFile catalog("build/tech-origins/catalog.json");assert(catalog.open(QIODevice::ReadOnly));
    const auto milestones=QJsonDocument::fromJson(catalog.readAll()).object()["milestones"].toObject();
    const auto originOrder=originSession["order"].toArray();
    const auto anchor=milestones[originOrder[0].toString()].toObject(),next=milestones[originOrder[1].toString()].toObject();
    const int validGap=next["earliest"].toInt()<=anchor["latest"].toInt()?0:1;
    const bool disjoint=next["earliest"].toInt()>anchor["latest"].toInt()||anchor["earliest"].toInt()>next["latest"].toInt();
    assert(disjoint); // This seeded fixture supplies an unambiguously wrong gap.
    s=resumedGames.command({{"op","tech_origins_place"},{"story","car"},{"card",originOrder[1]},{"gap",1-validGap},{"revision",1},{"id","wrong-origin"}});
    assert(s["receipt"].toObject()["status"]=="rejected"&&s["notice"].toString().isEmpty()&&s["quietUpdate"].toBool());
    assert(s["gameData"].toObject()["techOrigins"]==origins);
    s=resumedGames.command({{"op","tech_origins_place"},{"story","car"},{"card",originOrder[1]},{"gap",validGap},{"revision",1}});
    assert(s["receipt"].toObject()["status"]=="done"&&s["quietUpdate"].toBool());
    origins=s["gameData"].toObject()["techOrigins"].toObject();
    assert(origins["record"].toObject()["session"].toObject()["phase"]=="explain");
    resumedGames.stop();
    Session resumedOrigins(directory.path(),7);s=resumedOrigins.receive();assert(s["gameData"].toObject()["techOrigins"]==origins);resumedOrigins.stop();
    QFile saved(directory.path()+"/state.json");assert(saved.open(QIODevice::WriteOnly|QIODevice::Truncate));saved.write("{\"version\":999}");saved.close();
    Session corrupt(directory.path(),3);s=corrupt.receive();assert(!s["writable"].toBool());
    s=corrupt.command(draft("Must not overwrite",6));assert(!s["writable"].toBool());corrupt.stop();
    assert(saved.open(QIODevice::ReadOnly));assert(saved.readAll()=="{\"version\":999}");
    puts("Arcade IPC: drafts/AI regressions, six offline games, quiet moves, duplicate input rejection, undo, close/reopen and corrupt-save protection passed with a fake AI worker.");
}
