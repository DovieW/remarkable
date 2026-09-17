#include "../../src/paper-arcade/backend/ArcadeEngine.h"
#include <QCoreApplication>
#include <QFile>
#include <cassert>
#include <cstdio>
int main(int argc,char **argv) {
    QCoreApplication app(argc,argv);
    assert(TechOrigins::storyIds().size()==8);
    assert(!TechOrigins::ordered({"unknown"}));
    assert(!TechOrigins::ordered({"wheel","wheel"}));
    assert(TechOrigins::ordered({"wheel","bronze"})&&TechOrigins::ordered({"bronze","wheel"}));
    assert(TechOrigins::ordered({"condenser","cugnot"})&&TechOrigins::ordered({"cugnot","condenser"}));
    assert(!TechOrigins::ordered({"benz","copper"}));
    ArcadeEngine engine;auto old=engine.snapshot();old["version"]=3;old.remove("techOrigins");
    ArcadeEngine migrated;assert(migrated.load(old));auto migratedOld=migrated.snapshot();migratedOld["version"]=3;migratedOld.remove("techOrigins");assert(old==migratedOld);
    QJsonObject fixture;
    for(const auto &id:TechOrigins::storyIds())for(int c=0;c<4;c++) {
        auto run=[&](QJsonObject command){command["revision"]=engine.techOrigins.revision;command["story"]=id;return engine.offlineCommand(command);};
        assert(run({{"op","tech_origins_start"},{"chapter",c},{"seed",c+27}}).ok);
        while(true) {
            auto record=engine.techOrigins.progress[id].toObject(),session=record["session"].toObject();
            if(session["phase"]=="complete")break;
            if(session["phase"]=="explain") {
                TechOrigins loaded;assert(loaded.load(engine.techOrigins.json())&&loaded.json()==engine.techOrigins.json());
                if(id=="car"&&c==0)fixture["explain"]=engine.techOrigins.view();
                assert(run({{"op","tech_origins_continue"}}).ok);continue;
            }
            const auto placed=session["placed"].toArray();const auto card=session["order"].toArray()[placed.size()];
            bool accepted=false;
            for(int gap=0;gap<=placed.size();gap++) {
                QJsonObject command{{"op","tech_origins_place"},{"card",card},{"gap",gap},{"story",id},{"revision",engine.techOrigins.revision}};
                const auto before=engine.snapshot();auto result=engine.offlineCommand(command);
                if(result.ok){accepted=true;auto after=engine.snapshot();assert(!engine.offlineCommand(command).ok&&engine.snapshot()==after);break;}
                assert(result.message.isEmpty()&&!result.refresh&&engine.snapshot()==before);
            }
            assert(accepted);
        }
        TechOrigins loaded;assert(loaded.load(engine.techOrigins.json())&&loaded.json()==engine.techOrigins.json());
        if(id=="car"&&c==0)fixture["complete"]=engine.techOrigins.view();
    }
    for(const auto &id:TechOrigins::storyIds())assert(engine.techOrigins.progress[id].toObject()["seen"].toArray().size()==24);
    auto before=engine.snapshot(),bad=engine.techOrigins.json();bad["active"]="missing";
    assert(!engine.techOrigins.load(bad)&&engine.snapshot()==before);
    for(const auto &field:QStringList{"seen","completed","session"}) {
        bad=engine.techOrigins.json();auto records=bad["progress"].toObject(),record=records["car"].toObject();
        record[field]=QJsonValue();records["car"]=record;bad["progress"]=records;
        assert(!engine.techOrigins.load(bad)&&engine.snapshot()==before);
    }
    auto start=QJsonObject{{"op","tech_origins_start"},{"story","car"},{"chapter",3},{"seed",13},{"revision",engine.techOrigins.revision}};
    assert(engine.offlineCommand(start).ok);before=engine.snapshot();start["revision"]=engine.techOrigins.revision;assert(!engine.offlineCommand(start).ok&&engine.snapshot()==before);
    start["replace"]=true;assert(engine.offlineCommand(start).ok);
    fixture["choose"]=engine.techOrigins.view();
    for(const auto &id:ArcadeEngine::catalogIds())engine.command({{"op","open_app"},{"app",id}});
    assert(engine.recentlyOpened.size()==ArcadeEngine::catalogIds().size());assert(migrated.load(engine.snapshot()));
    if(argc==2&&QString(argv[1])=="--fixture"){fputs(QJsonDocument(fixture).toJson().constData(),stdout);return 0;}
    puts("Tech Origins: every story/chapter, interval ties, silent rejection, duplicate revisions, explain-phase resume, replay preservation, v3 migration and full MRU passed.");
}
