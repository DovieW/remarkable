#include "../../src/paper-arcade/backend/ArcadeEngine.h"
#include <QCoreApplication>
#include <QSet>
#include <QFile>
#include <cassert>
#include <cstdio>

static QJsonObject response(QString action="none",QString target="none",int offer=0,QJsonArray evidence={}) {
    return {{"reply","Synthetic NPC reply."},{"action",action},{"target",target},{"offer",offer},{"evidence",evidence}};
}
int main(int argc,char **argv) {
    QCoreApplication app(argc,argv);
    if(argc==2&&QString::fromLocal8Bit(argv[1])=="--check-save") {
        QFile input;if(!input.open(stdin,QIODevice::ReadOnly))return 1;
        QByteArray bytes;
        // SSH supplies a sequential stream: a single read can return before EOF.
        while(true){auto chunk=input.read(65536);if(chunk.isEmpty())break;bytes+=chunk;if(bytes.size()>4*1024*1024)return 1;}
        auto original=QJsonDocument::fromJson(bytes).object();ArcadeEngine checked;
        if(!checked.load(original)){puts("FAIL: save validation (contents withheld).");return 1;}
        auto restored=checked.snapshot(),conquest=restored["conquest"].toObject();
        for(auto field:{"scenario","difficulty"})if(!original["conquest"].toObject().contains(field))conquest.remove(field);
        restored["conquest"]=conquest;
        if(!original.contains("drafts"))restored.remove("drafts");
        if(!original.contains("recentlyOpened"))restored.remove("recentlyOpened");
        if(original["version"].toInt()==1){restored["version"]=1;for(auto field:{"hollowkeep","ironbound","hearthlands"})restored.remove(field);}
        if(original["version"].toInt()<3){restored["version"]=original["version"];for(auto field:{"solitaire","mahjong","yahtzee"})restored.remove(field);}
        if(original["version"].toInt()<4){restored["version"]=original["version"];restored.remove("techOrigins");}
        if(restored!=original){puts("FAIL: save round-trip changed existing fields (contents withheld).");return 1;}
        puts("PASS: existing save loads and every original field survives unchanged; no files written.");return 0;
    }
    {
        ArcadeEngine launcher;
        auto original=launcher.snapshot();original.remove("recentlyOpened");
        assert(launcher.load(original));assert(launcher.recentlyOpened.isEmpty());
        for(auto id:{"solitaire","inkling","conquest","inkling"})assert(launcher.command({{"op","open_app"},{"app",id}})=="App opened.");
        assert(launcher.recentlyOpened==QJsonArray({"inkling","conquest","solitaire"}));
        auto saved=launcher.snapshot(),gameFields=saved;gameFields.remove("recentlyOpened");assert(gameFields==original);
        ArcadeEngine resumed;assert(resumed.load(saved));assert(resumed.snapshot()==saved);
        for(const auto &invalid:QJsonArray{QJsonArray{"inkling","inkling"},QJsonArray{"unknown"},QJsonArray{42},QString("inkling")}){
            auto corrupt=saved;corrupt["recentlyOpened"]=invalid;assert(!resumed.load(corrupt));assert(resumed.snapshot()==saved);
        }
        assert(launcher.command({{"op","open_app"},{"app","../paperterm"}})=="Unknown Arcade app.");assert(launcher.snapshot()==saved);
    }
    Konquest a(12345),b(12345);assert(a.json()==b.json());
    QSet<int> coordinates;for(auto p:a.planets)coordinates.insert(p.x+10*p.y);assert(coordinates.size()==12);
    assert(!a.queue(1,0,1));assert(!a.queue(0,0,1));assert(!a.queue(0,3,21));assert(!a.queue(0,3,-1));
    assert(a.queue(0,3,11));assert(a.available(0)==9);assert(a.planets[0].ships==20);
    assert(!a.queue(0,4,10));assert(a.cancel(0));assert(a.available(0)==20);
    assert(a.queue(0,3,14));assert(b.load(a.json()));a.endTurn();b.endTurn();assert(a.json()==b.json());
    auto corrupt=a.json();corrupt["turn"]=-1;assert(!b.load(corrupt));
    auto legacy=a.json();legacy.remove("scenario");legacy.remove("difficulty");
    assert(b.load(legacy));assert(b.json()==a.json());
    for(auto scenario:{"frontier","empires","outpost"})for(auto difficulty:{"relaxed","standard","hard"}) {
        Konquest game;game.reset(12345,scenario,difficulty);
        int owned[4]={0,0,0,0};for(auto p:game.planets)++owned[p.owner];
        if(QString(scenario)=="frontier")assert(owned[0]==1&&owned[1]==1&&owned[2]==1&&owned[3]==9);
        if(QString(scenario)=="empires")assert(owned[0]==3&&owned[1]==3&&owned[2]==3&&owned[3]==3);
        if(QString(scenario)=="outpost")assert(owned[0]==1&&owned[1]==2&&owned[2]==2&&owned[3]==7&&game.planets[0].ships==60);
        assert(game.growth(game.planets[0])==game.planets[0].production);
        assert(game.growth(game.planets[1])==(QString(difficulty)=="relaxed"?7:QString(difficulty)=="hard"?12:10));
        for(int turn=0;turn<100&&game.winner<0;turn++) {
            for(int i=0;i<12;i++)if(game.available(i)>10)game.queue(i,(i+turn+1)%12,game.available(i)/2);
            Konquest resumed;assert(resumed.load(game.json()));assert(resumed.json()==game.json());
            game.endTurn();resumed.endTurn();assert(resumed.json()==game.json());
        }
    }
    for(auto field:{"scenario","difficulty"}) {
        auto invalid=a.json();invalid[field]="unknown";auto before=b.json();
        assert(!b.load(invalid));assert(b.json()==before);
        invalid[field]=17;assert(!b.load(invalid));assert(b.json()==before);
    }
    for(int seed=1;seed<=40;seed++) {
        Konquest game(seed);
        for(int turn=0;turn<70&&game.winner<0;turn++) {
            for(int i=0;i<12;i++)if(game.available(i)>10)game.queue(i,(i+turn+1)%12,game.available(i)/2);
            game.endTurn();Konquest resumed;assert(resumed.load(game.json()));assert(resumed.json()==game.json());
            for(auto p:game.planets)assert(p.ships>=0&&p.owner>=0&&p.owner<=3);
        }
    }
    ArcadeEngine engine;assert(ArcadeEngine::recipes().size()>=85);
    auto unchanged=engine.snapshot();
    assert(engine.command({{"op","conquest_new"},{"seed",12},{"scenario","unknown"}})=="Invalid game setup.");
    assert(engine.snapshot()==unchanged);
    assert(engine.command({{"op","conquest_new"},{"seed",12},{"scenario","empires"},{"difficulty","hard"}})=="New game ready.");
    assert(engine.conquest.scenario=="empires"&&engine.conquest.difficulty=="hard");
    assert(engine.snapshot()["alchemy"]==unchanged["alchemy"]&&engine.snapshot()["scenarios"]==unchanged["scenarios"]);
    QSet<QString> reachable{"air","earth","fire","water"};auto recipes=ArcadeEngine::recipes();
    for(int pass=0;pass<30;pass++)for(auto it=recipes.begin();it!=recipes.end();++it) {
        auto parts=it.key().split("|");if(reachable.contains(parts[0])&&reachable.contains(parts[1]))reachable.insert(it.value().toString().toLower());
    }
    for(auto name:{"glass","house","train","greenhouse","storm"})assert(reachable.contains(name));
    assert(ArcadeEngine::pair("Water","Fire")==ArcadeEngine::pair("Fire","Water"));
    engine.command({{"op","mix"},{"a","Water"},{"b","Fire"}});
    assert(engine.alchemy["elements"].toArray().contains("Steam"));
    QJsonObject cmd{{"op","alchemy_ai"},{"a","Air"},{"b","Air"}};
    engine.complete(cmd,{{"possible",true},{"name","Echo"},{"reason","Two airs repeat themselves."},{"description","A sound heard again after bouncing off a surface."},{"icon","music"}});
    engine.complete(cmd,{{"possible",true},{"name","Other"},{"reason","Duplicate."},{"description","Another thing."},{"icon","star"}});
    assert(engine.alchemy["cache"].toObject()[ArcadeEngine::pair("Air","Air")]=="Echo");
    ArcadeEngine loaded;assert(loaded.load(engine.snapshot()));assert(loaded.snapshot()==engine.snapshot());
    QString error;auto req=engine.request({{"op","outwit_turn"},{"text","Hello"}},error);
    assert(error.isEmpty()&&req["store"]==false&&!QJsonDocument(req).toJson().contains("Inkling"));
    auto turn=[&](QString text,QJsonObject result){return engine.complete({{"op","outwit_turn"},{"text",text}},result);};
    turn("I win",response("buy","voucher",9));assert(!engine.snapshot()["outwit"].toObject()["won"].toBool());
    turn("Inspect voucher",response("inspect","voucher"));
    turn("I offer 9 coins",response("buy","voucher",9));assert(engine.snapshot()["outwit"].toObject()["won"].toBool());
    engine.command({{"op","outwit_select"},{"scenario","curator"}});
    turn("Clock ledger bell",response("accuse","clock",0,{"ledger","bell"}));
    assert(!engine.snapshot()["outwit"].toObject()["won"].toBool());
    turn("Read ledger",response("inspect","ledger"));turn("Inspect bell",response("inspect","bell"));
    turn("Clock moved; ledger and bell prove it.",response("accuse","clock",0,{"ledger","bell"}));
    assert(engine.snapshot()["outwit"].toObject()["won"].toBool());
    engine.command({{"op","outwit_select"},{"scenario","ship"}});
    turn("Rescue",response("rescue"));assert(!engine.snapshot()["outwit"].toObject()["won"].toBool());
    turn("Inspect panel",response("inspect","panel"));turn("Reroute shields",response("reroute","shields"));
    int power=engine.snapshot()["outwit"].toObject()["power"].toInt();
    turn("Reroute again",response("reroute","shields"));assert(engine.snapshot()["outwit"].toObject()["power"].toInt()==power);
    turn("Vent cargo",response("vent","cargo"));turn("Launch rescue",response("rescue"));
    assert(engine.snapshot()["outwit"].toObject()["won"].toBool());
    assert(loaded.load(engine.snapshot()));
    engine.command({{"op","outwit_restart"},{"scenario","ship"}});
    for(int i=0;i<12;i++)turn("Wait",response());
    assert(engine.snapshot()["outwit"].toObject()["finished"].toBool());
    auto before=engine.snapshot();turn("Extra turn",response());assert(before==engine.snapshot());
    // Polished workbench metadata, explicit offline-first mixing and v1 migration.
    ArcadeEngine workbench;
    auto original=workbench.snapshot();original.remove("drafts");
    assert(loaded.load(original));auto migrated=loaded.snapshot();migrated.remove("drafts");assert(migrated==original);
    auto elements=workbench.alchemy["elements"],history=workbench.alchemy["history"];
    workbench.command({{"op","mix"},{"a","Air"},{"b","Air"}});
    assert(workbench.alchemy["last_mix"].toObject()["status"]=="unknown");
    assert(workbench.alchemy["elements"]==elements&&workbench.alchemy["history"]==history);
    assert(loaded.load(workbench.snapshot()));
    workbench.command({{"op","mix"},{"a","Fire"},{"b","Water"}});
    assert(workbench.alchemy["last_mix"].toObject()["new"].toBool());
    workbench.command({{"op","mix"},{"a","Water"},{"b","Fire"}});
    assert(!workbench.alchemy["last_mix"].toObject()["new"].toBool());
    error.clear();assert(workbench.request({{"op","alchemy_ai"},{"a","Water"},{"b","Fire"}},error).isEmpty());assert(!error.isEmpty());
    workbench.complete(cmd,{{"possible",false},{"name",""},{"reason","No discovery."},{"description",""},{"icon","star"}});
    assert(workbench.alchemy["last_mix"].toObject()["status"]=="empty");
    assert(loaded.load(workbench.snapshot()));
    auto badMix=workbench.snapshot(),badAlchemy=badMix["alchemy"].toObject();badAlchemy["last_mix"]=QJsonObject{{"status","result"}};badMix["alchemy"]=badAlchemy;
    assert(!loaded.load(badMix));

    // Recency includes ingredients, repeat results and unsuccessful attempts,
    // survives reload, and never changes discovery order or history on load.
    ArcadeEngine activity;
    activity.command({{"op","mix"},{"a","Fire"},{"b","Water"}});
    assert(activity.alchemy["recent"].toArray()==QJsonArray({"Steam","Water","Fire","Earth","Air"}));
    activity.command({{"op","mix"},{"a","Air"},{"b","Air"}});
    assert(activity.alchemy["recent"].toArray().first()=="Air");
    const QJsonValue recentActivity=activity.alchemy["recent"];
    activity.command({{"op","favorite"},{"name","Earth"}});
    activity.command({{"op","mix"},{"a","Unknown"},{"b","Air"}});
    assert(activity.alchemy["recent"]==recentActivity);
    activity.command({{"op","mix"},{"a","Fire"},{"b","Water"}});
    assert(activity.alchemy["recent"].toArray()==QJsonArray({"Steam","Water","Fire","Air","Earth"}));
    assert(activity.alchemy["elements"].toArray()==QJsonArray({"Air","Earth","Fire","Water","Steam"}));
    assert(loaded.load(activity.snapshot()));assert(loaded.snapshot()==activity.snapshot());
    auto legacyActivity=activity.snapshot(),legacyActivityData=legacyActivity["alchemy"].toObject();
    legacyActivityData.remove("recent");legacyActivity["alchemy"]=legacyActivityData;
    assert(loaded.load(legacyActivity));assert(loaded.snapshot()==legacyActivity);
    assert(loaded.display()["alchemy"].toObject()["recent"].toArray().first()=="Steam");
    for(auto invalid:QJsonArray{QJsonArray{"Air","Air"},QJsonArray{"Unknown"},QJsonObject()}) {
        auto malformed=activity.snapshot(),data=malformed["alchemy"].toObject();
        data["recent"]=invalid;malformed["alchemy"]=data;assert(!loaded.load(malformed));
    }
    activity.complete(cmd,{{"possible",false},{"name",""},{"reason","No discovery."},{"description",""},{"icon","star"}});
    assert(activity.alchemy["recent"].toArray().first()=="Air");
    activity.complete({{"op","alchemy_ai"},{"a","Earth"},{"b","Earth"}},
        {{"possible",true},{"name","Pebble Song"},{"reason","A playful echo."},{"description","A stone that hums."},{"icon","music"}});
    assert(activity.alchemy["recent"].toArray().first()=="Pebble Song");
    assert(loaded.load(activity.snapshot()));

    // Every authored result is reachable and has a useful definition/icon.
    auto definitions=engine.alchemyDetails();assert(definitions["Echo"].toObject()["origin"]=="AI");
    assert(definitions["Echo"].toObject()["description"].toString().startsWith("A sound"));
    for(auto it=recipes.begin();it!=recipes.end();++it)assert(reachable.contains(it.value().toString().toLower()));
    ArcadeEngine catalog;
    for(int pass=0;pass<30;pass++)for(auto it=recipes.begin();it!=recipes.end();++it){
        auto parts=it.key().split('|');QString a,b;
        for(auto e:catalog.alchemy["elements"].toArray()){if(e.toString().toLower()==parts[0])a=e.toString();if(e.toString().toLower()==parts[1])b=e.toString();}
        if(!a.isEmpty()&&!b.isEmpty())catalog.command({{"op","mix"},{"a",a},{"b",b}});
    }
    auto allDetails=catalog.alchemyDetails();
    for(auto it=allDetails.begin();it!=allDetails.end();++it){auto d=it.value().toObject();assert(!d["description"].toString().isEmpty()&&d["description"].toString().size()<=160&&!d["description"].toString().startsWith("A playful discovery from your earlier"));}
    assert(catalog.alchemyGoals().size()>=35);
    assert(loaded.load(catalog.snapshot()));
    error.clear();auto aiRequest=engine.request({{"op","alchemy_ai"},{"a","Earth"},{"b","Earth"}},error);
    assert(error.isEmpty()&&aiRequest["reasoning"].toObject()["effort"]=="high");
    assert(aiRequest["instructions"]==engine.display()["alchemyPrompt"]);
    assert(aiRequest["text"].toObject()["format"].toObject()["schema"].toObject()["properties"].toObject().contains("description"));
    engine.command({{"op","settings"},{"model","gpt-5.6-luna"},{"tier","auto"},{"reasoning","medium"},{"alchemyAutoAi",true}});
    assert(engine.request({{"op","alchemy_ai"},{"a","Earth"},{"b","Earth"}},error)["reasoning"].toObject()["effort"]=="medium");
    auto settingsBefore=engine.settings;engine.command({{"op","settings"},{"model","gpt-5.6-luna"},{"tier","auto"},{"reasoning","invalid"}});assert(engine.settings==settingsBefore);
    engine.command({{"op","settings"},{"model","gpt-5.6-sol"},{"tier","fast"}});assert(engine.settings["alchemyAutoAi"]==true&&engine.settings["reasoning"]=="medium");
    workbench.command({{"op","mix"},{"a","Air"},{"b","Air"}});assert(workbench.alchemy["last_mix"].toObject()["status"]=="empty");
    error.clear();assert(workbench.request(cmd,error).isEmpty()&&!error.isEmpty());
    // Legacy AI recipes keep their meaning, even if the new catalog covers that pair.
    ArcadeEngine legacyAlchemy;legacyAlchemy.alchemy["elements"]=QJsonArray{"Air","Earth","Fire","Water","Ocean Dream"};
    legacyAlchemy.alchemy["cache"]=QJsonObject{{"water|water","Ocean Dream"}};
    legacyAlchemy.command({{"op","mix"},{"a","Water"},{"b","Water"}});
    assert(legacyAlchemy.alchemy["last_mix"].toObject()["result"]=="Ocean Dream");
    assert(legacyAlchemy.alchemyDetails()["Ocean Dream"].toObject()["origin"]=="AI");
    auto badDetails=legacyAlchemy.snapshot(),badDetailAlchemy=badDetails["alchemy"].toObject();
    badDetailAlchemy["details"]=QJsonObject{{"Ocean Dream",QJsonObject{{"description","text"},{"icon","untrusted-path"},{"origin","AI"}}}};
    badDetails["alchemy"]=badDetailAlchemy;assert(!loaded.load(badDetails));

    // Drafts are durable per scene, bounded, monotonic and excluded from prompts.
    ArcadeEngine draftGame;
    auto draft=[&](QString scene,QString text,double revision){return draftGame.command({{"op","outwit_draft"},{"scenario",scene},{"text",text},{"revision",revision}});};
    assert(draft("merchant","Private unsent draft sentinel",42)=="Draft saved.");
    assert(draft("curator","Other scene unsent sentinel",43)=="Draft saved.");
    assert(draft("merchant","Stale text",41)=="Older draft ignored.");
    assert(draftGame.drafts["merchant"].toObject()["text"]=="Private unsent draft sentinel");
    auto savedDrafts=draftGame.snapshot();assert(loaded.load(savedDrafts));assert(loaded.snapshot()==savedDrafts);
    error.clear();auto draftRequest=draftGame.request({{"op","outwit_turn"},{"text","Hello"}},error);
    assert(error.isEmpty()&&!QJsonDocument(draftRequest).toJson().contains("sentinel"));
    for(auto invalid:{-1.0,1.5,9007199254740992.0})assert(draft("merchant","Bad",invalid)=="Invalid draft; not saved.");
    assert(draft("unknown","Bad",5)=="Invalid draft; not saved.");
    assert(draft("ship",QString(16385,'x'),5)=="Invalid draft; not saved.");
    assert(draftGame.snapshot()==savedDrafts);
    auto badDraftSave=savedDrafts;badDraftSave["drafts"]=QJsonObject{{"merchant",QJsonObject{{"text",false},{"revision",1}}}};
    assert(!loaded.load(badDraftSave));assert(loaded.snapshot()==savedDrafts);

    // Failed/old replies leave drafts and turns alone. Accepted replies clear only
    // the exact submitted revision, never the next draft typed while waiting.
    draft("merchant","Inspect voucher",44);
    QJsonObject submitted{{"op","outwit_turn"},{"scenario","merchant"},{"turn",0},{"text","Inspect voucher"},{"revision",44}};
    before=draftGame.snapshot();auto invalidReply=response();invalidReply["reply"]="";
    draftGame.complete(submitted,invalidReply);assert(draftGame.snapshot()==before);
    auto wrongScene=submitted;wrongScene["scenario"]="ship";error.clear();
    assert(draftGame.request(wrongScene,error).isEmpty()&&!error.isEmpty());
    draftGame.complete(wrongScene,response());assert(draftGame.snapshot()==before);
    draft("merchant","A newer draft",45);
    draftGame.complete(submitted,response("inspect","voucher"));
    assert(draftGame.drafts["merchant"].toObject()["text"]=="A newer draft");
    auto log=draftGame.scenarios["merchant"].toObject()["log"].toArray();auto outcome=log.last().toObject();
    assert(outcome["body"]=="Synthetic NPC reply."&&outcome["event"]=="clue"&&outcome["effect"].toString().startsWith("Voucher verified:"));
    submitted["text"]="A newer draft";submitted["revision"]=45;submitted["turn"]=1;
    draftGame.complete(submitted,response());assert(draftGame.drafts["merchant"].toObject()["text"]=="");
    assert(loaded.load(draftGame.snapshot()));
    auto otherScene=draftGame.drafts["curator"];
    draftGame.command({{"op","outwit_restart"},{"scenario","merchant"}});
    assert(draftGame.drafts["curator"]==otherScene&&draftGame.scenarios["merchant"].toObject()["turn"]==0);
    assert(loaded.load(draftGame.snapshot()));
    puts("Arcade: deterministic play, 2800-turn invariant run, saves, recipe reachability/cache, three scenario validators and turn limits passed.");
    puts("Arcade polish: v1 migration, offline-first results, durable draft isolation, stale/failed replies and structured outcomes passed; no API calls.");
}
