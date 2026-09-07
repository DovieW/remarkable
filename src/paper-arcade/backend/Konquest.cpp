/*
 * SPDX-FileCopyrightText: 2003 Russell Steffen <rsteffen@bayarea.net>
 * SPDX-FileCopyrightText: 2003 Stephan Zehetner <s.zehetner@nevox.org>
 * SPDX-FileCopyrightText: 2006 Dmitry Suzdalev <dimsuz@gmail.com>
 * SPDX-FileCopyrightText: 2006 Inge Wallin <inge@lysator.liu.se>
 * SPDX-FileCopyrightText: 2006 Pierre Ducroquet <pinaraf@pinaraf.info>
 * SPDX-License-Identifier: GPL-2.0-or-later
 *
 * Adapted from KDE Konquest v26.08.0 game.cpp and AiDefault::play().
 * Replaced KDE GUI/state-machine dependencies with a saved, deterministic,
 * headless engine and queued orders. See ../NOTICE.md for intentional changes.
 */
#include "Konquest.h"
#include <QSet>
#include <cmath>
#include <algorithm>

quint32 Konquest::random(quint32 bound) {
    rng^=rng<<13;rng^=rng>>17;rng^=rng<<5;
    return bound?rng%bound:0;
}
bool Konquest::validOptions(const QString &start,const QString &level) {
    return (start=="frontier"||start=="empires"||start=="outpost")&&
           (level=="relaxed"||level=="standard"||level=="hard");
}
int Konquest::growth(const Planet &p) const {
    const int percent=p.owner==1||p.owner==2?(difficulty=="relaxed"?75:difficulty=="hard"?125:100):100;
    return std::max(1,p.production*percent/100);
}
void Konquest::reset(quint32 value,QString start,QString level) {
    if(!validOptions(start,level))return;
    scenario=start;difficulty=level;
    seed=value?value:1;rng=seed;turn=1;winner=-1;
    planets.clear();fleets.clear();orders.clear();report.clear();
    for(int i=0;i<12;i++) {
        int x,y;bool valid;
        do {
            x=int(random(10));y=int(random(10));valid=true;
            for(const auto &p:planets)
                if((x==p.x&&y==p.y)||(i<3&&std::hypot(x-p.x,y-p.y)<4))valid=false;
        }while(!valid);
        planets.push_back({x,y,i<3?i:3,i<3?20:5+int(random(11)),
                           i<3?10:5+int(random(10)),i<3?40:30+int(random(60))});
    }
    if(scenario=="empires") {
        for(int i=0;i<9;i++){planets[i].owner=i%3;planets[i].ships=25;planets[i].production=10;planets[i].kill=40;}
    }else if(scenario=="outpost") {
        planets[0].ships=60;planets[0].production=14;
        for(int i=3;i<5;i++){planets[i].owner=i-2;planets[i].ships=20;planets[i].production=10;planets[i].kill=40;}
    }
}
int Konquest::travel(int from,int to) const {
    if(from<0||to<0||from>=int(planets.size())||to>=int(planets.size()))return 0;
    return std::max(1,int(std::ceil(std::hypot(planets[from].x-planets[to].x,planets[from].y-planets[to].y)/2.0)));
}
int Konquest::available(int from) const {
    if(from<0||from>=int(planets.size())||planets[from].owner!=0)return 0;
    int ships=planets[from].ships;
    for(const auto &f:orders)if(f.from==from)ships-=f.ships;
    return ships;
}
bool Konquest::queue(int from,int to,int ships) {
    if(winner!=-1||turn>=10000||from<0||to<0||from>=int(planets.size())||to>=int(planets.size())||
       from==to||ships<1||ships>available(from)||orders.size()>=24)return false;
    orders.push_back({from,to,0,ships,turn+travel(from,to),planets[from].kill});return true;
}
bool Konquest::cancel(int index) {
    if(index<0||index>=int(orders.size()))return false;
    orders.erase(orders.begin()+index);return true;
}
void Konquest::launch(const Fleet &fleet) {
    planets[fleet.from].ships-=fleet.ships;fleets.push_back(fleet);
}
void Konquest::bot(int owner) {
    for(int i=0;i<int(planets.size());i++) {
        const auto &home=planets[i];if(home.owner!=owner)continue;
        int ships=home.ships*7/10;if(ships<10)continue;
        int target=-1;double nearest=1e9;
        auto targeted=[&](int j){return std::any_of(fleets.begin(),fleets.end(),[&](const Fleet &f){return f.owner==owner&&f.to==j;});};
        for(int j=0;j<int(planets.size());j++) {
            const auto &p=planets[j];
            double distance=std::hypot(home.x-p.x,home.y-p.y);
            if(p.owner!=owner&&p.ships<ships&&distance<nearest&&!targeted(j)){target=j;nearest=distance;}
        }
        if(target<0) {
            nearest=1e9;
            for(int j=0;j<int(planets.size());j++) {
                const auto &p=planets[j];double distance=std::hypot(home.x-p.x,home.y-p.y);
                if(p.owner==owner&&p.ships<home.ships/2&&distance<nearest&&!targeted(j)) {
                    target=j;nearest=distance;ships=(home.ships-p.ships)/2;
                }
            }
        }
        if(target>=0&&ships>0)launch({i,target,owner,ships,turn+travel(i,target),home.kill});
    }
}
void Konquest::arrival(const Fleet &fleet) {
    auto &p=planets[fleet.to];int attackers=fleet.ships;
    const QString planet=QString(QChar('A'+fleet.to));
    if(p.owner==fleet.owner) {
        p.ships=std::min(99999,p.ships+attackers);
        report<<QString("%1: %2 reinforcements arrived.").arg(planet).arg(attackers);return;
    }
    // Konquest's defender-first simultaneous rolls, using fleet's launch strength.
    while(attackers>0&&p.ships>0) {
        int attackRoll=int(random(100)),defendRoll=int(random(100));
        if(defendRoll<p.kill)--attackers;
        if(attackers<=0)break;
        if(attackRoll<fleet.kill)--p.ships;
    }
    if(attackers>0) {
        p.owner=fleet.owner;p.ships=attackers;
        report<<QString("%1 captured by %2 with %3 ships.").arg(planet).arg(fleet.owner==0?"you":QString("bot %1").arg(fleet.owner)).arg(attackers);
    } else report<<QString("%1 held; %2 defenders remain.").arg(planet).arg(p.ships);
}
void Konquest::findWinner() {
    QSet<int> alive;
    for(const auto &p:planets)if(p.owner<3)alive.insert(p.owner);
    for(const auto &f:fleets)alive.insert(f.owner);
    if(alive.size()==1)winner=*alive.begin();
}
bool Konquest::endTurn() {
    if(winner!=-1||turn>=10000)return false;
    report.clear();
    for(const auto &f:orders)launch(f);
    orders.clear();bot(1);bot(2);++turn;
    std::vector<Fleet> remaining;
    for(const auto &f:fleets){if(f.arrival<=turn)arrival(f);else remaining.push_back(f);}
    fleets=remaining;
    for(auto &p:planets)if(p.owner<3)p.ships=std::min(99999,p.ships+growth(p));
    findWinner();
    if(report.empty())report<<"Fleets are travelling. Your worlds produced ships.";
    if(winner>=0)report<<(winner==0?"Victory: the galaxy is yours.":QString("Bot %1 controls the galaxy. Try a new seed.").arg(winner));
    return true;
}
QJsonObject Konquest::json() const {
    QJsonArray ps,fs,os,rs;
    for(const auto &p:planets)ps.append(QJsonObject{{"x",p.x},{"y",p.y},{"owner",p.owner},{"ships",p.ships},{"production",p.production},{"kill",p.kill}});
    auto pack=[](const Fleet &f){return QJsonObject{{"from",f.from},{"to",f.to},{"owner",f.owner},{"ships",f.ships},{"arrival",f.arrival},{"kill",f.kill}};};
    for(const auto &f:fleets)fs.append(pack(f));
    for(const auto &f:orders)os.append(pack(f));
    for(const auto &r:report)rs.append(r);
    return {{"planets",ps},{"fleets",fs},{"orders",os},{"report",rs},{"turn",turn},{"winner",winner},{"seed",double(seed)},{"rng",double(rng)},
            {"scenario",scenario},{"difficulty",difficulty}};
}
bool Konquest::load(const QJsonObject &v) {
    auto integer=[](const QJsonValue &x,int low,int high){return x.isDouble()&&x.toDouble()==x.toInt(low-1)&&x.toInt()>=low&&x.toInt()<=high;};
    if(!integer(v["turn"],1,10000)||!integer(v["winner"],-1,2)||v["planets"].toArray().size()!=12||
       v["fleets"].toArray().size()>256||v["orders"].toArray().size()>24||
       !v["rng"].isDouble()||v["rng"].toDouble()<1||v["rng"].toDouble()>4294967295.0||
       v["seed"].toDouble()<1||v["seed"].toDouble()>4294967295.0)return false;
    Konquest candidate;candidate.turn=v["turn"].toInt();candidate.winner=v["winner"].toInt();
    // Missing fields are legacy saves: retain their exact map, ships and RNG.
    candidate.scenario=v.contains("scenario")?v["scenario"].toString():"frontier";
    candidate.difficulty=v.contains("difficulty")?v["difficulty"].toString():"standard";
    if(!validOptions(candidate.scenario,candidate.difficulty))return false;
    candidate.seed=quint32(v["seed"].toDouble());candidate.rng=quint32(v["rng"].toDouble());
    candidate.planets.clear();QSet<int> cells;
    for(auto value:v["planets"].toArray()) {
        auto p=value.toObject();
        if(!integer(p["x"],0,9)||!integer(p["y"],0,9)||!integer(p["owner"],0,3)||
           !integer(p["ships"],0,99999)||!integer(p["production"],5,14)||!integer(p["kill"],30,89))return false;
        int cell=p["x"].toInt()+p["y"].toInt()*10;if(cells.contains(cell))return false;cells.insert(cell);
        candidate.planets.push_back({p["x"].toInt(),p["y"].toInt(),p["owner"].toInt(),p["ships"].toInt(),p["production"].toInt(),p["kill"].toInt()});
    }
    auto unpack=[&](const QJsonArray &array,bool queued){
        for(auto value:array) {
            auto f=value.toObject();
            if(!integer(f["from"],0,11)||!integer(f["to"],0,11)||f["from"]==f["to"]||
               !integer(f["owner"],0,2)||!integer(f["ships"],1,99999)||
               !integer(f["arrival"],candidate.turn+1,candidate.turn+7)||!integer(f["kill"],30,89))return false;
            Fleet fleet{f["from"].toInt(),f["to"].toInt(),f["owner"].toInt(),f["ships"].toInt(),f["arrival"].toInt(),f["kill"].toInt()};
            if(queued) {
                if(fleet.owner!=0||fleet.arrival!=candidate.turn+candidate.travel(fleet.from,fleet.to)||!candidate.queue(fleet.from,fleet.to,fleet.ships))return false;
            }else candidate.fleets.push_back(fleet);
        }
        return true;
    };
    candidate.orders.clear();candidate.fleets.clear();
    if(!unpack(v["fleets"].toArray(),false)||!unpack(v["orders"].toArray(),true))return false;
    candidate.report.clear();for(auto r:v["report"].toArray()){if(!r.isString()||r.toString().size()>512||candidate.report.size()>=100)return false;candidate.report<<r.toString();}
    *this=candidate;return true;
}
