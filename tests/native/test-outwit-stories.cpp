#include "../../src/paper-arcade/backend/ArcadeEngine.h"
#include "../../src/paper-arcade/backend/OutwitStories.h"
#include <QCoreApplication>
#include <cassert>
#include <cstdio>

static QJsonObject response(int movement=0,QString decision="continue") {
    return {{"reply","A conditional, nonfinal answer."},{"closing",decision=="continue"?"":"A final answer."},
            {"movement",movement},{"decision",decision}};
}
static QJsonObject command(const ArcadeEngine &e,QString text,int revision=0) {
    return {{"op","outwit_turn"},{"scenario",e.scenario},{"turn",e.scenarios[e.scenario].toObject()["turn"]},{"text",text},{"revision",revision}};
}
int main(int argc,char **argv) {
    QCoreApplication app(argc,argv);ArcadeEngine e,loaded;
    const QStringList ids{"signal","briar","broadcast","merchant","curator","ship"};
    if(argc==2&&QString::fromLocal8Bit(argv[1])=="--fixture") {
        for(const auto &id:ids)e.command({{"op","outwit_select"},{"scenario",id}});
        e.command({{"op","outwit_select"},{"scenario","signal"}});
        auto bytes=QJsonDocument(e.snapshot()).toJson();std::fwrite(bytes.constData(),1,size_t(bytes.size()),stdout);return 0;
    }
    const auto legacy=e.snapshot();
    for(const auto &id:ids) {
        e.command({{"op","outwit_select"},{"scenario",id}});
        e.command({{"op","outwit_draft"},{"scenario",id},{"text","Unsent-private-sentinel-"+id},{"revision",1}});
    }
    assert(e.scenarios.size()==6&&e.drafts.size()==6&&loaded.load(e.snapshot())&&loaded.snapshot()==e.snapshot());
    assert(e.conquest.json()==legacy["conquest"]&&e.snapshot()["alchemy"]==legacy["alchemy"]);
    assert(e.scenarios["merchant"]==legacy["scenarios"].toObject()["merchant"]);
    for(const auto &id:QStringList{"signal","briar","broadcast"}) {
        e.command({{"op","outwit_select"},{"scenario",id}});
        auto original=e.snapshot();QString error;auto cmd=command(e,"What are you most worried about?");
        auto request=e.request(cmd,error);auto bytes=QJsonDocument(request).toJson();
        assert(error.isEmpty()&&request["model"]=="gpt-5.6-luna"&&request["store"]==false);
        assert(!bytes.contains("sentinel")&&!bytes.contains("Synthetic other scene")&&!request.contains("tools"));
        auto input=request["input"].toArray();assert(input.size()==2&&input[0].toObject()["role"]=="assistant"&&input[1].toObject()["role"]=="user");
        const auto prompt=request["instructions"].toString();
        assert(prompt.contains("PUBLIC BRIEFING")&&prompt.contains("No magic phrases"));
        assert(!prompt.contains("%1")&&!prompt.contains("%5"));
        assert(request["text"].toObject()["format"].toObject()["schema"]==OutwitStories::responseSchema());
        // A model cannot directly set arbitrary state, exceed bounded movement,
        // consume a turn on malformed output, or use the old action schema.
        auto bad=response();bad["won"]=true;e.complete(cmd,bad);assert(e.snapshot()==original);
        bad=response(2);e.complete(cmd,bad);assert(e.snapshot()==original);
        bad=response();bad["movement"]=.5;e.complete(cmd,bad);assert(e.snapshot()==original);
        bad=response();bad["reply"]=QString(701,'a');e.complete(cmd,bad);assert(e.snapshot()==original);
        bad=response();bad["decision"]="win";e.complete(cmd,bad);assert(e.snapshot()==original);
        bad=response(1,"agree");bad["closing"]="";e.complete(cmd,bad);assert(e.snapshot()==original);
        // Premature proposed ending is not shown. Draft revision rules still hold.
        const QString first="I can help without making that choice for you.";
        e.command({{"op","outwit_draft"},{"scenario",id},{"text",first},{"revision",2}});
        cmd=command(e,first,2);
        e.complete(cmd,response(1,"agree"));auto s=e.scenarios[id].toObject();
        assert(s["turn"]==1&&!s["finished"].toBool()&&s["rapport"]==2);
        assert(s["log"].toArray().last().toObject()["body"]=="A conditional, nonfinal answer.");
        assert(e.drafts[id].toObject()["text"]=="");
        auto after=e.snapshot();e.complete(cmd,response(1,"agree"));assert(e.snapshot()==after); // stale reply
        e.complete(command(e,first),response(1,"agree"));s=e.scenarios[id].toObject();
        assert(s["rapport"]==2&&!s["won"].toBool()); // identical dialogue is not a points farm
        const QString next="Let's agree on one small step and who is responsible for it.";
        cmd=command(e,next,3);
        e.command({{"op","outwit_draft"},{"scenario",id},{"text","Newer draft survives"},{"revision",4}});
        assert(e.complete(cmd,response(1,"agree"))=="Scenario finished.");s=e.scenarios[id].toObject();
        assert(s["won"].toBool()&&s["finished"].toBool()&&s["outcome"]=="agreement");
        assert(s["log"].toArray().last().toObject()["body"]=="A final answer.");
        assert(!s["log"].toArray().last().toObject().contains("effect"));
        assert(e.drafts[id].toObject()["text"]=="Newer draft survives");
        assert(loaded.load(e.snapshot())&&loaded.snapshot()==e.snapshot());
        auto finished=e.snapshot();e.complete(command(e,"One more"),response());assert(e.snapshot()==finished);
        // A restart touches only its scene and draft, not other progress.
        auto other=e.scenarios,otherDrafts=e.drafts;other.remove(id);otherDrafts.remove(id);
        e.command({{"op","outwit_restart"},{"scenario",id}});
        auto remaining=e.scenarios,remainingDrafts=e.drafts;remaining.remove(id);remainingDrafts.remove(id);
        assert(remaining==other&&remainingDrafts==otherDrafts);
        // Natural goodbye, and a separately bounded unresolved conversation.
        e.complete(command(e,"Goodbye for now."),response(0,"leave"));
        assert(e.scenarios[id].toObject()["outcome"]=="walked_away"&&loaded.load(e.snapshot()));
        e.command({{"op","outwit_restart"},{"scenario",id}});
        for(int i=0;i<24;i++) {
            assert(e.complete(command(e,"A different question "+QString::number(i)),response()).endsWith(i==23?"finished.":"saved."));
            assert(loaded.load(e.snapshot())&&loaded.snapshot()==e.snapshot());
        }
        s=e.scenarios[id].toObject();assert(s["log"].toArray().size()==49&&s["outcome"]=="unresolved");
    }
    auto good=e.snapshot();
    for(const auto &field:QStringList{"rapport","turn","outcome","log","won","finished"}) {
        auto bad=good,scenes=bad["scenarios"].toObject(),s=scenes["signal"].toObject();s[field]=999;scenes["signal"]=s;bad["scenarios"]=scenes;
        assert(!loaded.load(bad)&&loaded.snapshot()==good);
    }
    assert(loaded.load(legacy)&&loaded.snapshot()==legacy);
    puts("Outwit conversations: six-scene save/draft isolation, legacy preservation, role-separated prompts, bounded endings, invalid/stale responses, repeat protection and 24-exchange resumes passed; no API calls.");
}
