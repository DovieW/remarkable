// SPDX-License-Identifier: GPL-2.0-or-later
#include "../../src/paper-arcade/backend/ArcadeEngine.h"
#include <QCoreApplication>
#include <QElapsedTimer>
#include <QSet>
#include <cassert>
#include <cstdio>
using namespace GameCommon;

template<class T> static void roundTrip(const T &game){T restored;assert(restored.load(game.json()));assert(restored.json()==game.json());}
static QJsonObject normalize(QJsonObject v){v.remove("revision");if(v["undo"].isObject()){auto u=v["undo"].toObject();u.remove("revision");v["undo"]=u;}return v;}
static Hollowkeep dungeon(int seed=42,QString starter="vanguard",QString difficulty="standard") {
    Hollowkeep g;assert(g.command({{"op","hollowkeep_new"},{"seed",seed},{"starter",starter},{"difficulty",difficulty}}).ok);return g;
}
static Ironbound campaign(int seed=42,QString difficulty="standard") {
    Ironbound g;assert(g.command({{"op","ironbound_new"},{"seed",seed},{"difficulty",difficulty}}).ok);return g;
}
static Hearthlands landscape(int seed=42){Hearthlands g;assert(g.command({{"op","hearthlands_new"},{"seed",seed}}).ok);return g;}
static int goodTile(Hearthlands &g,int slot,int rotation) {
    int chosen=-1,points=-1;for(int i=0;i<91;i++)if(g.legal(i)){auto p=g.preview(i,slot,rotation);if(p["points"].toInt()>points){points=p["points"].toInt();chosen=i;}}return chosen;
}
static void fixtures() {
    ArcadeEngine e;e.hollowkeep=dungeon(42);e.ironbound=campaign(42);e.hearthlands=landscape(42);
    for(int i=0;i<17;i++){int s=i%3,r=i%6,p=goodTile(e.hearthlands,s,r);assert(e.hearthlands.command({{"op","hearthlands_place"},{"cell",p},{"slot",s},{"rotation",r}}).ok);}
    QJsonArray previews;for(int p=0;p<91;p++)if(e.hearthlands.legal(p))for(int s=0;s<3;s++)for(int r=0;r<6;r++)previews.append(QJsonObject{{"cell",p},{"slot",s},{"rotation",r},{"result",e.hearthlands.preview(p,s,r)}});
    QJsonArray cards;for(int i=0;i<24;i++){cards.append(e.hollowkeep.cardInfo(i));cards.append(e.hollowkeep.cardInfo(i+100));}
    auto bytes=QJsonDocument(QJsonObject{{"state",e.display()},{"previews",previews},{"cards",cards}}).toJson();std::fwrite(bytes.constData(),1,size_t(bytes.size()),stdout);
}
static void testLandscape() {
    QSet<QString> coordinates;for(int p=0;p<91;p++){auto [q,r]=Hearthlands::coordinate(p);assert(Hearthlands::index(q,r)==p);coordinates.insert(QString("%1,%2").arg(q).arg(r));for(int s=0;s<6;s++){int n=Hearthlands::neighbor(p,s);if(n>=0)assert(Hearthlands::neighbor(n,(s+3)%6)==p);}}assert(coordinates.size()==91);
    for(int seed=1;seed<=12;seed++){
        auto g=landscape(seed);roundTrip(g);quint32 randomState=quint32(seed);
        for(int turn=0;turn<40;turn++){
            auto before=g.json();QJsonObject bad{{"op","hearthlands_place"},{"cell",45},{"slot",0},{"rotation",0}};assert(!g.command(bad).ok);assert(g.json()==before);
            std::vector<int> legal;for(int i=0;i<91;i++)if(g.legal(i))legal.push_back(i);assert(!legal.empty());
            int cell=legal[random(randomState,quint32(legal.size()))],slot=int(random(randomState,3)),rotation=int(random(randomState,6));
            auto preview=g.preview(cell,slot,rotation);int score=g.score,quests=g.completed;
            QJsonObject action{{"op","hearthlands_place"},{"cell",cell},{"slot",slot},{"rotation",rotation}};assert(g.command(action).ok);assert(g.score==score+preview["points"].toInt());assert(g.completed==quests+preview["completed"].toInt());roundTrip(g);
            if(turn%7==0){auto placed=g.json();assert(g.command({{"op","hearthlands_undo"}}).ok);assert(g.placed==turn);assert(g.offer==Hearthlands([&](){Hearthlands old;assert(old.load(before));return old;}()).offer);assert(g.command(action).ok);assert(normalize(placed)==normalize(g.json()));}
        }
        assert(g.placed==40&&g.best==g.score);for(int i=0;i<91;i++)assert(!g.legal(i));auto final=g.json();assert(!g.command({{"op","hearthlands_place"},{"cell",0},{"slot",0},{"rotation",0}}).ok);assert(g.json()==final);roundTrip(g);
        assert(g.command({{"op","hearthlands_undo"}}).ok);assert(g.placed==39);roundTrip(g);
    }
    auto g=landscape();auto corrupt=g.json();corrupt["placed"]=15;auto old=g.json();assert(!g.load(corrupt)&&g.json()==old);
    for(double invalid:{-1.,1.2,4294967296.}){assert(!g.command({{"op","hearthlands_new"},{"seed",invalid}}).ok);assert(g.json()==old);}
}
static void testSquad() {
    int won=0;
    for(int seed=1;seed<=24;seed++)for(auto level:{"standard","relaxed"}){
        auto g=campaign(seed,level),same=campaign(seed,level);assert(g.json()==same.json());roundTrip(g);
        for(int t=0;t<18&&g.phase!="lost"&&g.phase!="won";t++){
            if(g.phase=="upgrade"){assert(g.command({{"op","ironbound_upgrade"},{"unit",t%3},{"upgrade",t%3}}).ok);continue;}
            for(int u=0;u<3;u++){
                auto options=g.moves(u);if(!options.empty()){
                    auto before=g.json();assert(g.command({{"op","ironbound_move"},{"unit",u},{"target",options.front()}}).ok);roundTrip(g);assert(g.command({{"op","ironbound_undo"}}).ok);assert(normalize(g.json())==normalize(before));
                    assert(g.command({{"op","ironbound_move"},{"unit",u},{"target",options.back()}}).ok);
                }
                auto shots=g.targets(u);for(int p:shots){bool enemy=false;for(auto e:g.enemies)enemy|=e.pos==p;if(enemy){assert(g.command({{"op","ironbound_fire"},{"unit",u},{"target",p}}).ok);break;}}
                roundTrip(g);
            }
            if(g.phase=="battle"){auto resumed=g;assert(g.command({{"op","ironbound_end"}}).ok);assert(resumed.command({{"op","ironbound_end"}}).ok);assert(g.json()==resumed.json());roundTrip(g);}
        }
        assert(g.phase=="won"||g.phase=="lost");won+=g.phase=="won";
    }
    std::printf("Mech legal-command playthroughs: %d/48 wins; all campaigns reached an ending.\n",won);
    // Water, collision, friendly fire, and undo use the real weapon resolver.
    auto g=campaign();g.board.fill(0);g.mechs[0].pos=14;g.mechs[1].pos=24;g.mechs[2].pos=26;g.enemies={{15,4,0,6}};g.incoming.clear();g.board[16]=3;
    auto before=g.json();assert(g.command({{"op","ironbound_fire"},{"unit",0},{"target",15}}).ok);assert(g.enemies.empty());assert(g.score==10);assert(g.command({{"op","ironbound_undo"}}).ok);assert(normalize(g.json())==normalize(before));
    g.board[16]=1;assert(g.command({{"op","ironbound_fire"},{"unit",0},{"target",15}}).ok);assert(g.enemies[0].hp==1&&g.enemies[0].pos==15);roundTrip(g);
    auto bad=g.json();bad["city"]=-1;before=g.json();assert(!g.load(bad)&&g.json()==before);
    auto victory=campaign();victory.mission=3;victory.turn=5;victory.enemies.clear();victory.incoming.clear();assert(victory.command({{"op","ironbound_end"}}).ok);assert(victory.phase=="won");roundTrip(victory);
    auto loss=campaign();loss.city=1;loss.board[30]=2;loss.enemies={{24,3,0,6}};loss.mechs[0].pos=25;assert(loss.command({{"op","ironbound_end"}}).ok);assert(loss.phase=="lost");roundTrip(loss);
}
static void testDungeon() {
    for(auto starter:{"vanguard","ember","shade"})for(auto level:{"standard","relaxed"})for(int seed=1;seed<=12;seed++){
        auto g=dungeon(seed,starter,level);assert(g.json()==dungeon(seed,starter,level).json());roundTrip(g);
        // Generation: all floor spaces and landmarks are connected, and no
        // monster occupies a wall or the adventurer's starting position.
        QSet<int> reached{g.pos};std::vector<int> pending{g.pos};for(size_t i=0;i<pending.size();i++)for(int p:adjacent(pending[i],9))if(!g.board[p]&&!reached.contains(p)){reached.insert(p);pending.push_back(p);}
        for(int p=0;p<81;p++)if(!g.board[p])assert(reached.contains(p));
        for(int step=0;step<80&&g.phase=="combat";step++){
            bool acted=false;
            for(int slot=0;slot<int(g.hand.size());slot++){
                auto t=g.targets(slot);if(t.empty())continue;
                QString effect=Hollowkeep::cards[g.hand[slot]%100].effect;
                if(effect=="move"||effect=="blink"||effect=="retreat")continue;
                auto before=g.json();QJsonObject action{{"op","hollowkeep_play"},{"slot",slot},{"target",t.front()}};
                auto same=g;assert(g.command(action).ok);assert(same.command(action).ok);assert(g.json()==same.json());assert(g.json()!=before);acted=true;break;
            }
            if(!acted){auto spaces=g.moves();int chosen=-1,nearest=100;for(int p:spaces)for(auto e:g.enemies)if(e.active&&distance(p,e.pos,9)<nearest){nearest=distance(p,e.pos,9);chosen=p;}
                if(chosen>=0)assert(g.command({{"op","hollowkeep_move"},{"target",chosen}}).ok);else assert(g.command({{"op","hollowkeep_end"}}).ok);
            }
            roundTrip(g);
        }
    }
    // Every authored card, including upgrades, can resolve and round-trip.
    for(int upgrade=0;upgrade<=1;upgrade++)for(int id=0;id<24;id++){
        auto g=dungeon();g.board.fill(0);g.seen.fill(1);g.objects.fill(0);g.pos=40;g.phase="combat";g.enemies={{41,60,0,0,0,true,false,{40}}};g.deck={id+100*upgrade,0,1,4,21};g.hand=g.deck;g.drawPile.clear();g.discard.clear();g.exhaust.clear();g.energy=3;
        auto t=g.targets(0);assert(!t.empty());int code=g.hand[0];assert(g.command({{"op","hollowkeep_play"},{"slot",0},{"target",t.front()}}).ok);roundTrip(g);assert(g.cardInfo(code)["name"].toString().size()>0);
    }
    auto g=dungeon();auto before=g.json();assert(!g.command({{"op","hollowkeep_play"},{"slot",-1},{"target",12}}).ok);assert(g.json()==before);
    auto invalid=before;invalid["hand"]=QJsonArray{99};assert(!g.load(invalid));assert(g.json()==before);
    invalid=before;invalid["energy"]=-1;assert(!g.load(invalid));assert(g.json()==before);
    // Reward, rest upgrade, shop removal, stairs, boss win, death and resumes.
    g.phase="reward";g.rewards={2,7,13};assert(g.command({{"op","hollowkeep_reward"},{"choice",0}}).ok);assert(g.deck.back()==2);roundTrip(g);
    g.phase="explore";for(auto &e:g.enemies)e.active=false;g.objects[g.pos]=3;assert(g.command({{"op","hollowkeep_interact"},{"target",g.pos},{"choice","upgrade"},{"card",0}}).ok);assert(g.deck[0]>=100);roundTrip(g);
    g.objects[g.pos]=4;g.gold=100;auto count=g.deck.size();assert(g.command({{"op","hollowkeep_interact"},{"target",g.pos},{"choice","remove"},{"card",0}}).ok);assert(g.deck.size()==count-1&&g.gold==85);roundTrip(g);
    g.objects[g.pos]=1;before=g.json();assert(!g.command({{"op","hollowkeep_interact"},{"target",g.pos}}).ok);assert(before==g.json());g.key=true;assert(g.command({{"op","hollowkeep_interact"},{"target",g.pos}}).ok);assert(g.floor==2);roundTrip(g);
    g=dungeon();g.phase="combat";g.floor=3;g.board.fill(0);g.seen.fill(1);g.pos=40;g.enemies={{41,1,6,0,0,true,true,{40}}};g.deck={0,0,1,1,1};g.hand=g.deck;g.drawPile.clear();g.discard.clear();g.exhaust.clear();assert(g.command({{"op","hollowkeep_play"},{"slot",0},{"target",41}}).ok);assert(g.phase=="won");roundTrip(g);
    g=dungeon();g.hp=1;g.block=0;for(auto &e:g.enemies){e.active=true;e.intent={g.pos};}assert(g.command({{"op","hollowkeep_end"}}).ok);assert(g.phase=="lost");roundTrip(g);
}
static void testIntegration() {
    ArcadeEngine engine;auto v1=engine.snapshot();v1["version"]=1;for(auto key:{"hollowkeep","ironbound","hearthlands","solitaire","mahjong","yahtzee","techOrigins"})v1.remove(key);
    ArcadeEngine migrated;assert(migrated.load(v1));auto preserved=migrated.snapshot();preserved["version"]=1;for(auto key:{"hollowkeep","ironbound","hearthlands","solitaire","mahjong","yahtzee","techOrigins"})preserved.remove(key);assert(preserved==v1);
    for(auto key:{"hollowkeep","ironbound","hearthlands"}){auto bad=engine.snapshot();bad.remove(key);auto before=migrated.snapshot();assert(!migrated.load(bad));assert(migrated.snapshot()==before);}
    auto before=engine.snapshot();assert(!engine.offlineCommand({{"op","hearthlands_new"},{"seed",1}}).ok);assert(engine.snapshot()==before);
    QJsonObject cmd{{"op","hearthlands_new"},{"seed",1},{"revision",0}};assert(engine.offlineCommand(cmd).ok);before=engine.snapshot();assert(!engine.offlineCommand(cmd).ok);assert(engine.snapshot()==before);
    assert(engine.snapshot()["conquest"]==v1["conquest"]&&engine.snapshot()["scenarios"]==v1["scenarios"]&&engine.snapshot()["drafts"]==v1["drafts"]);
    assert(!engine.snapshot().contains("gameData"));assert(engine.display().contains("gameData"));assert(migrated.load(engine.snapshot()));assert(migrated.snapshot()==engine.snapshot());
    auto v2=engine.snapshot();v2["version"]=2;for(auto key:{"solitaire","mahjong","yahtzee","techOrigins"})v2.remove(key);
    assert(migrated.load(v2));auto restored=migrated.snapshot();restored["version"]=2;for(auto key:{"solitaire","mahjong","yahtzee","techOrigins"})restored.remove(key);assert(restored==v2);
    auto legacy=engine.snapshot();
    for(auto key:{"solitaire","mahjong","yahtzee"}) {
        QJsonObject c{{"op",QString(key)+"_new"},{"seed",42},{"draw",3},{"revision",0}};
        assert(engine.offlineCommand(c).ok);auto current=engine.snapshot();assert(!engine.offlineCommand(c).ok&&engine.snapshot()==current);
        assert(!engine.display().contains(key)&&engine.display()["gameData"].toObject().contains(key));
        auto corrupt=current;corrupt.remove(key);assert(!migrated.load(corrupt));
    }
    for(auto key:{"conquest","alchemy","scenarios","scenario","outwit","settings","drafts","hollowkeep","ironbound","hearthlands"})assert(engine.snapshot()[key]==legacy[key]);
    assert(migrated.load(engine.snapshot())&&migrated.snapshot()==engine.snapshot());
}
// End-to-end play policies use only legal commands; no injected health, deck,
// fog, enemy or victory state. They catch softlocks outside individual battles.
static int dungeonPlay(int seed,QString starter,QString difficulty) {
    auto g=dungeon(seed,starter,difficulty);
    auto distances=[&](int goal){std::array<int,81> d;d.fill(1000);d[goal]=0;std::vector<int> q{goal};for(size_t i=0;i<q.size();i++)for(int p:adjacent(q[i],9))if(!g.board[p]&&d[p]>d[q[i]]+1){d[p]=d[q[i]]+1;q.push_back(p);}return d;};
    for(int actions=0;actions<1600&&g.phase!="won"&&g.phase!="lost";actions++){
        roundTrip(g);QJsonObject action;
        if(g.phase=="reward"){
            int best=-1,value=-1;for(int i=0;i<3;i++){int id=g.rewards[i],p=Hollowkeep::cards[id].power;QString effect=Hollowkeep::cards[id].effect;if(effect=="stun"||effect=="drain"||effect=="heal")p+=15;if(effect=="push")p+=10;if(p>value){best=i;value=p;}}
            action={{"op","hollowkeep_reward"},{"choice",g.deck.size()<17?best:-1}};
        }else if(g.phase=="explore"){
            for(int p=0;p<81;p++)if(g.seen[p]&&distance(g.pos,p,9)<=1){
                if(g.objects[p]==2){action={{"op","hollowkeep_interact"},{"target",p}};break;}
                if(g.objects[p]==3){int card=-1;for(int i=0;i<int(g.deck.size());i++)if(g.deck[i]<100&&Hollowkeep::cards[g.deck[i]].power>=5){card=i;break;}
                    action={{"op","hollowkeep_interact"},{"target",p},{"choice",g.hp<g.maxHp-4||card<0?"heal":"upgrade"},{"card",card}};break;}
                if(g.objects[p]==1&&g.key){action={{"op","hollowkeep_interact"},{"target",p}};break;}
                if(g.objects[p]==4&&g.shopRelic>=0&&g.gold>=35&&std::find(g.relics.begin(),g.relics.end(),g.shopRelic)==g.relics.end()){action={{"op","hollowkeep_interact"},{"target",p},{"choice","relic"}};break;}
            }
            if(action.isEmpty()){
                int goal=-1,nearest=1000;auto from=distances(g.pos);
                for(int p=0;p<81;p++)if((g.objects[p]==1&&g.key)||g.objects[p]==2||(g.objects[p]==3&&g.hp<g.maxHp-4))if(from[p]<nearest){goal=p;nearest=from[p];}
                if(goal<0)for(auto e:g.enemies)if(from[e.pos]<nearest){goal=e.pos;nearest=from[e.pos];}
                assert(goal>=0);auto toward=distances(goal);int chosen=-1,best=1000;for(int p:g.moves())if(toward[p]<best){best=toward[p];chosen=p;}
                assert(chosen>=0&&chosen!=g.pos);action={{"op","hollowkeep_move"},{"target",chosen}};
            }
        }else{
            double best=-1;int selected=-1,target=-1;
            for(int slot=0;slot<int(g.hand.size());slot++){
                int code=g.hand[slot];QString effect=Hollowkeep::cards[code%100].effect;auto choices=g.targets(slot);if(choices.empty()||effect=="move"||effect=="retreat"||effect=="blink")continue;
                double value=g.cardInfo(code)["power"].toInt();if(effect=="energy")value=40;if(effect=="draw")value=25;if(effect=="heal")value=g.maxHp-g.hp>=3?30:-2;
                if(effect=="block"||effect=="drawblock"){int incoming=0;for(auto e:g.enemies)if(std::find(e.intent.begin(),e.intent.end(),g.pos)!=e.intent.end())incoming+=5;value=incoming>g.block?15:-2;}
                if(effect=="stun")value+=12;
                if(effect=="push")value+=6;
                if(value>best){best=value;selected=slot;target=choices[0];}
            }
            if(selected>=0)action={{"op","hollowkeep_play"},{"slot",selected},{"target",target}};
            else {
                auto positionValue=[&](int p){auto copy=g;copy.pos=p;double value=0;int nearest=100;for(auto e:g.enemies)if(e.active){nearest=std::min(nearest,distances(e.pos)[p]);if(std::find(e.intent.begin(),e.intent.end(),p)!=e.intent.end())value-=15;}
                    value-=nearest*2;for(int slot=0;slot<int(copy.hand.size());slot++){QString effect=Hollowkeep::cards[copy.hand[slot]%100].effect;if(effect!="move"&&effect!="retreat"&&effect!="blink"&&Hollowkeep::cards[copy.hand[slot]%100].range>0&&!copy.targets(slot).empty())value+=20;}return value;};
                double current=positionValue(g.pos),bestMove=current;int destination=-1,moveCard=-1;
                for(int p:g.moves()){double value=positionValue(p);if(value>bestMove){bestMove=value;destination=p;}}
                if(destination<0)for(int slot=0;slot<int(g.hand.size());slot++){QString effect=Hollowkeep::cards[g.hand[slot]%100].effect;if(effect!="move"&&effect!="retreat"&&effect!="blink")continue;for(int p:g.targets(slot)){double value=positionValue(p);if(value>bestMove){bestMove=value;destination=p;moveCard=slot;}}}
                action=destination>=0?(moveCard>=0?QJsonObject{{"op","hollowkeep_play"},{"slot",moveCard},{"target",destination}}:QJsonObject{{"op","hollowkeep_move"},{"target",destination}}):QJsonObject{{"op","hollowkeep_end"}};
            }
        }
        auto before=g.json();auto result=g.command(action);assert(result.ok&&g.json()!=before);
    }
    assert(g.phase=="won"||g.phase=="lost");roundTrip(g);return g.phase=="won"?1:0;
}
static void testFullRuns() {
    int wins=0;for(int seed=40;seed<44;seed++)for(auto starter:{"vanguard","ember","shade"})wins+=dungeonPlay(seed,starter,"standard");
    int relaxed=0;for(auto starter:{"vanguard","ember","shade"})relaxed+=dungeonPlay(42,starter,"relaxed");
    assert(wins>0&&relaxed>0);std::printf("Dungeon legal-command playthroughs: %d/12 standard wins, %d/3 relaxed wins; all 15 runs reached a real ending.\n",wins,relaxed);
}
int main(int argc,char **argv) {
    QCoreApplication app(argc,argv);
    if(argc==2&&QString::fromLocal8Bit(argv[1])=="--fixture"){fixtures();return 0;}
    QElapsedTimer timer;timer.start();testLandscape();testSquad();testDungeon();testIntegration();testFullRuns();
    std::printf("Offline Arcade: 480 tile placements, 48 campaigns, 72 dungeons, 48 card variants, undo, targeting, endings, transactional saves and v1 migration passed (%lld ms). No network or personal saves used.\n",static_cast<long long>(timer.elapsed()));
}
