// SPDX-License-Identifier: GPL-2.0-or-later
#include "ArcadeEngine.h"
#include "AiClient.h"
#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QSaveFile>
#include <QFileInfo>
#include <QDateTime>
#include <QRegularExpression>
#include <curl/curl.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <sys/stat.h>
#include <poll.h>
#include <unistd.h>
#include <thread>
#include <atomic>
#include <cstring>
#include <cstdio>
#include <cerrno>

namespace {
#ifdef ARCADE_TESTING
// Compiled only by the offline IPC suite, never by the tablet build.
const QByteArray testDirectory=qgetenv("ARCADE_TEST_DIRECTORY");
const QByteArray testStatePath=testDirectory+"/state.json";
const char *directory=testDirectory.constData();
const char *statePath=testStatePath.constData();
#else
constexpr const char *directory="/home/root/.local/share/paper-arcade";
constexpr const char *statePath="/home/root/.local/share/paper-arcade/state.json";
#endif
struct Header{quint32 type,length;};
bool sendMessage(int fd,quint32 type,const QByteArray &body) {
    Header h{type,quint32(body.size())};
    return send(fd,&h,sizeof(h),MSG_NOSIGNAL)==sizeof(h)&&
        (body.isEmpty()||send(fd,body.constData(),size_t(body.size()),MSG_NOSIGNAL)==body.size());
}
bool save(const ArcadeEngine &engine) {
    QSaveFile file(statePath);file.setDirectWriteFallback(false);
    if(!file.open(QIODevice::WriteOnly))return false;
    file.setPermissions(QFileDevice::ReadOwner|QFileDevice::WriteOwner);
    QByteArray body=QJsonDocument(engine.snapshot()).toJson(QJsonDocument::Compact);
    return file.write(body)==body.size()&&file.commit();
}
bool quietNotice(const QString &notice,const ArcadeEngine &engine) {
    return QStringList{"Games save after every action. Conquest and known Alchemy recipes work offline.",
        "New game ready.","Fleet queued; ships launch on End Turn.","Order cancelled.",
        "Favorite added.","Favorite removed.","Scenario ready.","Draft saved.","Older draft ignored.",
        "Arcade AI settings saved separately from Inkling.","Objective achieved.","Scenario finished.","Conversation saved.",
        "No useful discovery this time. Try a different pair."}.contains(notice)||
        notice==engine.alchemy["last"].toString()||
        QRegularExpression("^Turn [0-9]+ (· saved|/ 12 saved\\.)$").match(notice).hasMatch();
}
}
int main(int argc,char **argv) {
    QCoreApplication app(argc,argv);
    ArcadeEngine engine;
    if(argc==2&&!std::strcmp(argv[1],"--fixture")) {
        QByteArray body=QJsonDocument(engine.display()).toJson();std::fwrite(body.constData(),1,size_t(body.size()),stdout);return 0;
    }
    if(argc==2&&!std::strcmp(argv[1],"--story-smoke")) {
        // Explicit opt-in: at most nine paid synthetic exchanges. This branch
        // returns before opening any save or AppLoad socket. Never auto-run it.
        const char *scripts[][4]={
            {"signal","What are you afraid will happen if we keep it?",
             "Then let's keep it isolated. No transmitter, no reply. You and another crew member can watch every test. We don't have to call it your brother.",
             "I'll check the voice against the archive offline, with a second specialist watching. If anything tries to transmit, we stop. Will you hold off on deleting it while we do that?"},
            {"briar","You said you're frightened too. Of what?",
             "I won't ask you to kill it. But the village needs more than your word that it means no harm. Could you help us keep watch while its wing heals?",
             "I'll take a watch and ask the hunters to meet us without torches, though I can't promise they'll agree. Will you come with me and help keep it away from the houses until it can leave?"},
            {"broadcast","What makes you hesitate? Is it the source, or something else?",
             "We can protect the source without burying the story. Keep the original, check the inspection records with an independent editor, and publish only what we can verify, without the identifying audio.",
             "I'll help check the records and find an editor who agrees to protect the source. You keep the original. If the facts check out, will you release a redacted account instead of playing the raw tape?"}
        };
        curl_global_init(CURL_GLOBAL_DEFAULT);std::atomic_bool cancel{false};bool ok=true;
        for(const auto &script:scripts) {
            engine.command({{"op","outwit_select"},{"scenario",script[0]}});
            for(int i=1;i<=3;i++) {
                QString error;auto scene=engine.scenarios[engine.scenario].toObject();
                if(scene["finished"].toBool())break;
                QJsonObject command{{"op","outwit_turn"},{"scenario",script[0]},{"turn",scene["turn"]},{"text",script[i]}};
                auto request=engine.request(command,error);QJsonObject response;
                if(error.isEmpty())response=requestArcadeAi(request,cancel,error);
                if(error.isEmpty()) {
                    auto notice=engine.complete(command,response);
                    if(engine.scenarios[engine.scenario].toObject()["turn"].toInt()!=scene["turn"].toInt()+1)error=notice;
                }
                auto now=engine.scenarios[engine.scenario].toObject();
                QJsonObject report{{"scene",script[0]},{"exchange",i},{"ok",error.isEmpty()},{"player",script[i]}};
                if(error.isEmpty()){report["reply"]=now["log"].toArray().last().toObject()["body"];report["outcome"]=now["outcome"];}
                else {
                    report["error"]=error; // Sanitized client/engine error, never a provider body.
                    // Shape diagnostics for this authored synthetic test only.
                    if(!response.isEmpty())report["shape"]=QJsonObject{{"fields",response.size()},
                        {"reply_chars",response["reply"].toString().size()},{"closing_chars",response["closing"].toString().size()},
                        {"movement",response["movement"]},{"decision",response["decision"]}};
                }
                auto bytes=QJsonDocument(report).toJson(QJsonDocument::Compact);std::fwrite(bytes.constData(),1,size_t(bytes.size()),stdout);std::fputc('\n',stdout);std::fflush(stdout);
                if(!error.isEmpty()){ok=false;break;}
            }
            if(!ok)break;
        }
        curl_global_cleanup();return ok?0:1;
    }
    if(argc==2&&!std::strcmp(argv[1],"--ai-smoke")) {
        curl_global_init(CURL_GLOBAL_DEFAULT);std::atomic_bool cancel{false};QString error;
        QJsonObject command{{"op","alchemy_ai"},{"a","Air"},{"b","Air"}};
        auto response=requestArcadeAi(engine.request(command,error),cancel,error);
        if(error.isEmpty())engine.complete(command,response);
        auto status=engine.alchemy["last_mix"].toObject()["status"].toString();
        bool ok=error.isEmpty()&&(status=="result"||status=="empty");
        puts(ok?"PASS: synthetic Arcade structured-output request; no game files modified.":"FAIL: synthetic AI test; credentials and provider response withheld.");
        curl_global_cleanup();return ok?0:1;
    }
    if(argc!=2||std::strlen(argv[1])>=sizeof(sockaddr_un::sun_path))return 2;
#ifdef ARCADE_TESTING
    if(!testDirectory.startsWith("/tmp/arcade-ipc.")||testDirectory.contains("/../"))return 2;
#endif
    umask(0077);
    if(!QDir().mkpath(directory))return 1;
    struct stat info;
    if(lstat(directory,&info)||!S_ISDIR(info.st_mode)||info.st_uid!=geteuid()||(info.st_mode&077))return 1;
    QString notice="Games save after every action. Conquest and known Alchemy recipes work offline.";
    bool writable=true;
    if(!lstat(statePath,&info)) {
        if(!S_ISREG(info.st_mode)||info.st_uid!=geteuid()||(info.st_mode&077)||info.st_size>4*1024*1024)return 1;
        QFile file(statePath);
        if(!file.open(QIODevice::ReadOnly)||!engine.load(QJsonDocument::fromJson(file.readAll()).object())) {
            // Never overwrite an unrecognized/corrupt personal save with a fresh game.
            writable=false;notice="Save could not be read. It has NOT been overwritten. Restore a verified backup before playing.";
        }
    } else if(errno!=ENOENT)return 1;
    int fd=socket(AF_UNIX,SOCK_SEQPACKET,0);if(fd<0)return 1;
    sockaddr_un address{};address.sun_family=AF_UNIX;std::strcpy(address.sun_path,argv[1]);
    if(connect(fd,reinterpret_cast<sockaddr *>(&address),sizeof(address))){close(fd);return 1;}
    curl_global_init(CURL_GLOBAL_DEFAULT);
    std::atomic_bool cancel{false},ready{false};std::thread worker;bool busy=false;
    QJsonObject pending,result,receipt;QString failure,lastAlchemyRequest;
    QString noticeKind=writable?"info":"error";
    auto acknowledge=[&](const QJsonObject &command,const QString &status) {
        receipt={{"id",command["id"].toString().left(80)},{"op",command["op"]},{"status",status}};
    };
    auto snapshot=[&](bool screenChanged=true){
        auto value=engine.display();value["busy"]=busy;value["notice"]=notice;value["writable"]=writable;
        value["noticeKind"]=noticeKind;value["receipt"]=receipt;
        value["quietUpdate"]=!screenChanged;
        value["lastAlchemyRequest"]=lastAlchemyRequest;
        value["inklingAvailable"]=QFileInfo::exists("/home/root/xovi/exthome/appload/inkling/manifest.json");
        return sendMessage(fd,101,QJsonDocument(value).toJson(QJsonDocument::Compact));
    };
    snapshot();
    bool running=true;
    while(running) {
        if(ready.exchange(false)) {
            worker.join();busy=false;
            if(cancel.load())failure="AI request cancelled. Your draft is kept.";
            notice=failure.isEmpty()?engine.complete(pending,result):failure;
            noticeKind=failure.isEmpty()&&quietNotice(notice,engine)?"info":"error";
            acknowledge(pending,noticeKind=="info"?"done":cancel.load()?"cancelled":"error");
            if(failure.isEmpty()&&!save(engine)){writable=false;notice="Save failed. Stop playing and restore writable storage; current session remains in memory.";}
            snapshot();
        }
        pollfd event{fd,POLLIN,0};int polled=poll(&event,1,100);
        if(polled<0){if(errno==EINTR)continue;break;}
        if(!polled)continue;
        if(event.revents&(POLLERR|POLLHUP|POLLNVAL))break;
        Header header{};
        if(recv(fd,&header,sizeof(header),0)!=sizeof(header)||header.length>131072)break;
        QByteArray body(int(header.length),0);
        if(header.length&&recv(fd,body.data(),header.length,0)!=header.length)break;
        if(header.type==UINT32_MAX){running=false;continue;}
        if(header.type==UINT32_MAX-1||header.type==3){snapshot();continue;}
        if(header.type!=1)continue;
        QJsonParseError parse;auto document=QJsonDocument::fromJson(body,&parse);
        if(parse.error!=QJsonParseError::NoError||!document.isObject()){notice="Invalid application command.";noticeKind="error";snapshot();continue;}
        auto command=document.object();auto op=command["op"].toString();
        if(op=="cancel_ai"){if(busy){cancel=true;notice="Cancelling AI request…";}snapshot();continue;}
        if(op=="open_app"&&writable) {
            const auto id=command["app"].toString();
            if(!ArcadeEngine::catalogId(id)||(id=="inkling"&&!QFileInfo::exists("/home/root/xovi/exthome/appload/inkling/manifest.json"))) {
                notice="App is not available.";noticeKind="error";acknowledge(command,"error");snapshot();continue;
            }
            const auto before=engine.recentlyOpened;
            engine.command(command);
            if(!save(engine)) {
                engine.recentlyOpened=before;writable=false;notice="Could not save recent apps.";noticeKind="error";acknowledge(command,"error");
            } else {
                if(!busy){notice.clear();noticeKind="info";}
                acknowledge(command,"done");
            }
            snapshot(false);continue;
        }
        // Draft writes stay available during the worker's immutable AI request.
        // They never replace its receipt or Thinking/error notice.
        if(writable&&op=="outwit_draft") {
            auto message=engine.command(command);
            if(!quietNotice(message,engine)){notice=message;noticeKind="error";}
            else if(!save(engine)){writable=false;notice="Could not save your draft. Current text remains in memory.";noticeKind="error";}
            snapshot(!writable||!quietNotice(message,engine));continue;
        }
        if(!writable||busy){notice=busy?"An AI turn is in progress. Cancel it before changing games.":"Save is read-only; no changes made.";noticeKind="error";acknowledge(command,"error");snapshot();continue;}
        // One explicit MIX may opt into one AI call. Known recipes and remembered
        // misses never call the network; snapshots/reconnects never initiate work.
        if(op=="mix"&&engine.settings["alchemyAutoAi"].toBool()) {
            auto key=ArcadeEngine::pair(command["a"].toString(),command["b"].toString());
            auto elements=engine.alchemy["elements"].toArray();
            if(elements.contains(command["a"])&&elements.contains(command["b"])&&
               !ArcadeEngine::recipes().contains(key)&&!engine.alchemy["cache"].toObject().contains(key)&&
               !engine.alchemy.value("misses").toObject().contains(key)) {
                op="alchemy_ai";command["op"]=op;
            }
        }
        if(ArcadeEngine::offlineOp(op)) {
            const auto outcome=engine.offlineCommand(command);
            const bool silentRejection=!outcome.ok&&outcome.message.isEmpty()&&op=="tech_origins_place";
            notice=outcome.message;noticeKind=outcome.ok||silentRejection?"info":"error";
            acknowledge(command,outcome.ok?"done":silentRejection?"rejected":"error");
            if(outcome.ok&&!save(engine)){writable=false;notice="Could not save the game. Current state remains in memory; storage needs attention.";noticeKind="error";acknowledge(command,"error");}
            snapshot(outcome.refresh||!writable);
        } else if(op=="alchemy_ai"||op=="outwit_turn") {
            failure.clear();auto request=engine.request(command,failure);
            if(!failure.isEmpty()){notice=failure;noticeKind="error";acknowledge(command,"error");snapshot();continue;}
            if(op=="alchemy_ai")lastAlchemyRequest=request["instructions"].toString()+"\n\nREQUEST INPUT\n"+
                request["input"].toArray().last().toObject()["content"].toString();
            pending=command;cancel=false;busy=true;notice="Thinking…";noticeKind="info";acknowledge(command,"pending");snapshot();
            worker=std::thread([&,request]{result=requestArcadeAi(request,cancel,failure);ready.store(true);});
        } else {
            notice=engine.command(command);
            noticeKind=quietNotice(notice,engine)?"info":"error";
            acknowledge(command,noticeKind=="info"?"done":"error");
            if(!save(engine)){writable=false;notice="Could not save the game. Current state remains in memory; storage needs attention.";}
            const bool localEdit=op=="mix"||op=="favorite"||op=="order"||op=="cancel_order";
            // These change a small part of the page, not the whole board.
            // Preserve full clears for new games, turns, AI results and errors.
            snapshot(!localEdit||noticeKind!="info"||!writable);
        }
    }
    cancel=true;if(worker.joinable())worker.join();
    if(writable&&!save(engine))std::fputs("Arcade save failed during exit.\n",stderr);
    close(fd);curl_global_cleanup();return 0;
}
