// SPDX-License-Identifier: GPL-2.0-or-later
#include "Ironbound.h"
#include <QSet>
using namespace GameCommon;

int Ironbound::enemyAt(int p) const {for(size_t i=0;i<enemies.size();i++)if(enemies[i].hp>0&&enemies[i].pos==p)return int(i);return -1;}
int Ironbound::mechAt(int p) const {for(int i=0;i<3;i++)if(mechs[i].hp>0&&mechs[i].pos==p)return i;return -1;}
bool Ironbound::occupied(int p) const {return enemyAt(p)>=0||mechAt(p)>=0;}
void Ironbound::damage(int p,int amount) {
    int e=enemyAt(p),m=mechAt(p);if(e>=0)enemies[e].hp=std::max(0,enemies[e].hp-amount);
    else if(m>=0)mechs[m].hp=std::max(0,mechs[m].hp-amount);
    else if(p>=0&&p<36&&board[p]==2)city=std::max(0,city-amount);
}
void Ironbound::push(int p,int delta) {
    int e=enemyAt(p),m=mechAt(p);if(e<0&&m<0)return;
    int destination=shifted(p,delta,6);
    if(destination<0||board[destination]==1||board[destination]==2||occupied(destination)){
        damage(p,1);if(destination>=0)damage(destination,1);return;
    }
    if(e>=0){enemies[e].pos=destination;if(board[destination]==3)enemies[e].hp=0;}
    else {mechs[m].pos=destination;if(board[destination]==3)mechs[m].hp=0;}
}
void Ironbound::clean() {
    for(auto e:enemies)if(e.hp<=0)score+=10;
    enemies.erase(std::remove_if(enemies.begin(),enemies.end(),[](const Enemy &e){return e.hp<=0;}),enemies.end());
    if(city==0||std::all_of(mechs.begin(),mechs.end(),[](const Mech &m){return m.hp==0;})){phase="lost";best=std::max(best,score);}
}
std::vector<int> Ironbound::moves(int unit) const {
    if(phase!="battle"||unit<0||unit>2||mechs[unit].hp==0||mechs[unit].moved)return {};
    std::vector<int> result,queue{mechs[unit].pos};std::array<int,36> dist;dist.fill(-1);dist[queue[0]]=0;
    for(size_t i=0;i<queue.size();i++)if(dist[queue[i]]<3)for(int p:adjacent(queue[i],6))if(dist[p]<0&&board[p]==0&&!occupied(p)){dist[p]=dist[queue[i]]+1;queue.push_back(p);result.push_back(p);}
    return result;
}
std::vector<int> Ironbound::targets(int unit) const {
    if(phase!="battle"||unit<0||unit>2||mechs[unit].hp==0||mechs[unit].acted)return {};
    std::vector<int> result;int range=(unit==0?1:unit==1?6:4)+mechs[unit].range;
    for(int delta:{-6,1,6,-1}){
        int p=mechs[unit].pos;for(int d=0;d<range;d++){p=shifted(p,delta,6);if(p<0||board[p]==1)break;
            if(occupied(p)||board[p]==2){result.push_back(p);break;}}
    }return result;
}
std::vector<int> Ironbound::attack(const Enemy &e) const {
    std::vector<int> result;int p=e.pos,range=e.type==0?1:e.type==1?6:3;
    for(int d=0;d<range;d++){p=shifted(p,e.direction,6);if(p<0||board[p]==1)break;result.push_back(p);if(occupied(p)||board[p]==2)break;}return result;
}
void Ironbound::telegraph() {
    for(auto &e:enemies){
        int target=31,bestDistance=100;
        for(int p=0;p<36;p++)if(board[p]==2||mechAt(p)>=0){int d=distance(e.pos,p,6);if(d<bestDistance){bestDistance=d;target=p;}}
        int dx=target%6-e.pos%6,dy=target/6-e.pos/6;
        e.direction=std::abs(dx)>std::abs(dy)?(dx>0?1:-1):(dy>=0?6:-6);
    }
    incoming.clear();if(turn>=5)return;
    QSet<int> used;int count=mission==3||turn>=3?2:1;
    for(int i=0;i<count;i++){
        int p=int(random(rng,6));while(used.contains(p))p=(p+1)%6;used.insert(p);
        int type=int(random(rng,quint32(std::min(3,mission+1))));incoming.push_back({p,type==2?4:3,type,6});
    }
}
void Ironbound::battlefield() {
    board.fill(0);layout=int(random(rng,6));
    static const int rocks[6][3]={{7,10,20},{8,16,19},{7,15,22},{9,13,23},{10,14,18},{8,17,21}};
    for(int p:rocks[layout])board[p]=1;
    board[layout%2?14:15]=3;for(int p:{31,32,34})board[p]=2;
    for(int i=0;i<3;i++){mechs[i].pos=24+2*i;mechs[i].hp=mechs[i].maxHp;mechs[i].acted=false;mechs[i].moved=false;}
    enemies={{0,3,0,6},{5,3,1,6}};if(mission>1)enemies.push_back({3,4,2,6});turn=1;phase="battle";undo={};report.clear();telegraph();
}
void Ironbound::remember(){undo.append(json(false));while(undo.size()>6)undo.removeFirst();}
GameResult Ironbound::command(const QJsonObject &v){auto next=*this;auto result=next.apply(v);if(result.ok){next.revision=revision+1;*this=next;}return result;}
GameResult Ironbound::apply(const QJsonObject &v) {
    auto op=v["op"].toString();
    if(op=="ironbound_new") {
        if(!seedValid(v["seed"])||!levelValid(v["difficulty"].toString()))return {false,"Choose a valid campaign setup."};
        int record=best;*this=Ironbound();best=record;seed=rng=quint32(v["seed"].toDouble());difficulty=v["difficulty"].toString();city=difficulty=="relaxed"?9:6;battlefield();return {true,"Squad deployed.",true};
    }
    if(op=="ironbound_upgrade") {
        if(phase!="upgrade"||!integer(v["unit"],0,2)||!integer(v["upgrade"],0,2))return {false,"Choose a mech and an upgrade between missions."};
        auto &m=mechs[v["unit"].toInt()];int choice=v["upgrade"].toInt();if(choice==0)m.power++;else if(choice==1)m.range++;else m.maxHp+=2;
        mission++;battlefield();return {true,"Next settlement reached.",true};
    }
    if(op=="ironbound_undo") {
        if(undo.isEmpty())return {false,"No action to undo this turn."};
        auto history=undo;auto previous=history.takeAt(history.size()-1).toObject();int record=best;
        if(!load(previous,false))return {false,"Undo could not be restored."};
        undo=history;best=std::max(best,record);return {true,"Action undone."};
    }
    if(phase!="battle")return {false,"This battle has ended."};
    if(op=="ironbound_move"||op=="ironbound_fire") {
        if(!integer(v["unit"],0,2)||!integer(v["target"],0,35))return {false,"Choose a mech and a highlighted target."};
        int unit=v["unit"].toInt(),target=v["target"].toInt();auto valid=op=="ironbound_move"?moves(unit):targets(unit);
        if(std::find(valid.begin(),valid.end(),target)==valid.end())return {false,"That action is not available."};
        remember();auto &m=mechs[unit];
        if(op=="ironbound_move"){m.pos=target;m.moved=true;}else {
            int delta=step(m.pos,target,6);damage(target,(unit==2?1:2)+m.power);push(target,unit==2?-delta:delta);m.acted=true;clean();
        }
        return {true,"Squad action saved."};
    }
    if(op!="ironbound_end")return {false,"Unknown squad action."};
    undo={};report.clear();int beforeCity=city,number=0;
    // Stable vector order is the visible attack order. Fallen attackers do not act.
    for(size_t i=0;i<enemies.size();i++)if(enemies[i].hp>0){auto e=enemies[i];auto path=attack(e);for(int p:path)if(occupied(p)||board[p]==2){damage(p,e.type==0?2:1);if(e.type==2)push(p,e.direction);break;}number++;}
    clean();report.append(QString("%1 attacks resolved").arg(number));
    if(city<beforeCity)report.append(QString("Settlement −%1").arg(beforeCity-city));
    if(phase=="lost")return {true,"The settlement fell.",true};
    score+=5;
    if(turn==5){score+=city*10;phase=mission==3?"won":"upgrade";incoming.clear();if(phase=="won")best=std::max(best,score);return {true,phase=="won"?"All settlements defended.":"Settlement defended.",true};}
    // Reposition after attacks, then resolve the previously displayed spawns.
    for(auto &e:enemies){int p=shifted(e.pos,e.direction,6);if(p>=0&&board[p]==0&&!occupied(p))e.pos=p;}
    for(auto e:incoming){if(occupied(e.pos)){damage(e.pos,1);report.append("Reinforcement blocked: 1 damage");}else if(enemies.size()<12)enemies.push_back(e);}
    clean();if(phase=="lost")return {true,"The squad was lost.",true};
    turn++;for(auto &m:mechs){m.moved=false;m.acted=false;}telegraph();return {true,"Next turn ready."};
}
QJsonObject Ironbound::json(bool includeUndo) const {
    QJsonArray tiles,units,foes,waves,notes;for(int p:board)tiles.append(p);
    for(auto m:mechs)units.append(QJsonObject{{"pos",m.pos},{"hp",m.hp},{"maxHp",m.maxHp},{"power",m.power},{"range",m.range},{"moved",m.moved},{"acted",m.acted}});
    auto pack=[](const Enemy &e){return QJsonObject{{"pos",e.pos},{"hp",e.hp},{"type",e.type},{"direction",e.direction}};};
    for(auto e:enemies)foes.append(pack(e));
    for(auto e:incoming)waves.append(pack(e));
    for(auto s:report)notes.append(s);
    QJsonObject out{{"phase",phase},{"difficulty",difficulty},{"seed",double(seed)},{"rng",double(rng)},{"revision",revision},{"mission",mission},{"turn",turn},{"city",city},{"score",score},{"best",best},{"layout",layout},{"board",tiles},{"mechs",units},{"enemies",foes},{"incoming",waves},{"report",notes}};
    if(includeUndo)out["undo"]=undo;
    return out;
}
QJsonObject Ironbound::view() const {
    auto out=json(false);QJsonArray units,foes;int i=0;
    for(auto m:json(false)["mechs"].toArray()){auto row=m.toObject();row["moves"]=array(moves(i));row["targets"]=array(targets(i));row["name"]=QStringList{"Brawler","Lancer","Anchor"}[i++];units.append(row);}
    i=0;for(auto e:enemies){auto row=out["enemies"].toArray()[i].toObject();row["attack"]=array(attack(e));row["damage"]=e.type==0?2:1;row["order"]=++i;foes.append(row);}
    out["mechs"]=units;out["enemies"]=foes;out["canUndo"]=!undo.isEmpty();return out;
}
bool Ironbound::load(const QJsonObject &v,bool allowUndo) {
    Ironbound n;auto state=v["phase"].toString();
    if(!QStringList{"idle","battle","upgrade","won","lost"}.contains(state)||!levelValid(v["difficulty"].toString())||!seedValid(v["seed"])||!seedValid(v["rng"]))return false;
    for(auto k:{"revision","score","best"})if(!integer(v[k],0,1000000000))return false;
    if(!integer(v["mission"],1,3)||!integer(v["turn"],1,5)||!integer(v["city"],0,9)||!integer(v["layout"],0,5))return false;
    n.phase=state;n.difficulty=v["difficulty"].toString();n.seed=quint32(v["seed"].toDouble());n.rng=quint32(v["rng"].toDouble());n.revision=v["revision"].toInt();n.mission=v["mission"].toInt();n.turn=v["turn"].toInt();n.city=v["city"].toInt();n.score=v["score"].toInt();n.best=v["best"].toInt();n.layout=v["layout"].toInt();
    std::vector<int> tiles;if(!ints(v["board"],tiles,0,3,36,36))return false;std::copy(tiles.begin(),tiles.end(),n.board.begin());
    if(!v["mechs"].isArray()||v["mechs"].toArray().size()!=3||!v["enemies"].isArray()||v["enemies"].toArray().size()>12||!v["incoming"].isArray()||v["incoming"].toArray().size()>2)return false;
    QSet<int> positions;for(int i=0;i<3;i++){
        auto m=v["mechs"].toArray()[i].toObject();if(!integer(m["pos"],0,35)||!integer(m["hp"],0,8)||!integer(m["maxHp"],4,8)||!integer(m["power"],0,2)||!integer(m["range"],0,2)||!m["moved"].isBool()||!m["acted"].isBool()||m["hp"].toInt()>m["maxHp"].toInt())return false;
        n.mechs[i]={m["pos"].toInt(),m["hp"].toInt(),m["maxHp"].toInt(),m["power"].toInt(),m["range"].toInt(),m["moved"].toBool(),m["acted"].toBool()};
        if(state!="idle"&&m["hp"].toInt()>0){if(positions.contains(m["pos"].toInt())||n.board[m["pos"].toInt()]!=0)return false;positions.insert(m["pos"].toInt());}
    }
    auto readEnemies=[&](const QJsonArray &a,std::vector<Enemy> &out,bool wave){QSet<int> seen;for(auto item:a){auto e=item.toObject();if(!integer(e["pos"],0,35)||!integer(e["hp"],1,4)||!integer(e["type"],0,2)||!integer(e["direction"],-6,6))return false;int p=e["pos"].toInt(),dir=e["direction"].toInt();if((std::abs(dir)!=1&&std::abs(dir)!=6)||seen.contains(p)||(!wave&&(positions.contains(p)||n.board[p]!=0))||(wave&&p>=6))return false;seen.insert(p);out.push_back({p,e["hp"].toInt(),e["type"].toInt(),dir});}return true;};
    if(!readEnemies(v["enemies"].toArray(),n.enemies,false)||!readEnemies(v["incoming"].toArray(),n.incoming,true))return false;
    if(!v["report"].isArray()||v["report"].toArray().size()>8)return false;
    for(auto note:v["report"].toArray()){if(!note.isString()||note.toString().size()>100)return false;n.report.append(note.toString());}
    if((state=="won"&&(n.mission!=3||n.turn!=5))||(state=="upgrade"&&(n.mission>=3||n.turn!=5))||(state=="battle"&&n.city==0))return false;
    if(allowUndo){if(!v["undo"].isArray()||v["undo"].toArray().size()>6)return false;n.undo=v["undo"].toArray();for(auto old:n.undo){Ironbound previous;if(!old.isObject()||!previous.load(old.toObject(),false)||previous.seed!=n.seed||previous.mission!=n.mission||previous.turn!=n.turn||previous.phase!="battle")return false;}}
    *this=n;return true;
}
