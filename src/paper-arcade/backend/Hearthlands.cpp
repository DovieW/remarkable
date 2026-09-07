// SPDX-License-Identifier: GPL-2.0-or-later
#include "Hearthlands.h"
#include <QSet>
using namespace GameCommon;

std::pair<int,int> Hearthlands::coordinate(int n) {
    static const auto coordinates=[](){std::array<std::pair<int,int>,91> a{};int i=0;for(int q=-5;q<=5;q++)for(int r=-5;r<=5;r++)if(std::abs(q+r)<=5)a[i++]={q,r};return a;}();
    return n>=0&&n<91?coordinates[n]:std::pair<int,int>{99,99};
}
int Hearthlands::index(int q,int r) {
    if(std::abs(q)>5||std::abs(r)>5||std::abs(q+r)>5)return -1;
    static const auto lookup=[](){std::array<int,121> a{};a.fill(-1);for(int i=0;i<91;i++){auto [x,y]=coordinate(i);a[(x+5)*11+y+5]=i;}return a;}();
    return lookup[(q+5)*11+r+5];
}
int Hearthlands::neighbor(int cell,int side) {
    static constexpr int dq[]={1,0,-1,-1,0,1},dr[]={0,1,1,0,-1,-1};
    auto [q,r]=coordinate(cell);return index(q+dq[side],r+dr[side]);
}
int Hearthlands::edge(int p,int rotation,int side) {
    if(p<4)return p;
    int primary=(p-4)/3,secondary=(primary+1+(p-4)%3)%4;
    return (side-rotation+6)%6<4?primary:secondary;
}
bool Hearthlands::legal(int cell) const {
    if(!started||placed>=40||cell<0||cell>=91||board[cell].pattern>=0)return false;
    for(int s=0;s<6;s++){int n=neighbor(cell,s);if(n>=0&&board[n].pattern>=0)return true;}return false;
}
std::array<int,4> Hearthlands::regions() const {
    std::array<int,4> largest{};
    for(int terrain=0;terrain<4;terrain++) {
        QSet<int> visited;
        for(int start=0;start<91;start++) {
            if(board[start].pattern<0||visited.contains(start))continue;
            bool has=false;for(int s=0;s<6;s++)has|=edge(board[start].pattern,board[start].rotation,s)==terrain;
            if(!has)continue;
            std::vector<int> queue{start};visited.insert(start);
            for(size_t p=0;p<queue.size();p++)for(int s=0;s<6;s++) {
                int a=queue[p],b=neighbor(a,s);
                if(b<0||board[b].pattern<0||visited.contains(b))continue;
                if(edge(board[a].pattern,board[a].rotation,s)==terrain&&edge(board[b].pattern,board[b].rotation,(s+3)%6)==terrain){visited.insert(b);queue.push_back(b);}
            }
            largest[terrain]=std::max(largest[terrain],int(queue.size()));
        }
    }
    return largest;
}
QJsonObject Hearthlands::preview(int cell,int slot,int rotation) const {
    if(!legal(cell)||slot<0||slot>2||rotation<0||rotation>5)return {{"legal",false}};
    auto next=*this;next.board[cell]={offer[slot],rotation};int matches=0;
    for(int s=0;s<6;s++){int n=neighbor(cell,s);if(n>=0&&board[n].pattern>=0&&edge(offer[slot],rotation,s)==edge(board[n].pattern,board[n].rotation,(s+3)%6))matches++;}
    int points=matches*2+(matches==6?12:0),finished=0;auto groups=next.regions();QJsonArray progress;
    for(auto g:goals){progress.append(groups[g.terrain]);if(groups[g.terrain]>=g.target){points+=20+5*g.target;finished++;}}
    return {{"legal",true},{"points",points},{"matches",matches},{"progress",progress},{"completed",finished}};
}
GameResult Hearthlands::command(const QJsonObject &v) {
    auto next=*this;auto result=next.apply(v);if(result.ok){next.revision=revision+1;*this=next;}return result;
}
GameResult Hearthlands::apply(const QJsonObject &v) {
    auto op=v["op"].toString();
    if(op=="hearthlands_new") {
        if(!seedValid(v["seed"]))return {false,"Choose a valid landscape seed."};
        int record=best;*this=Hearthlands();best=record;started=true;seed=rng=quint32(v["seed"].toDouble());board[index(0,0)]={2,0};
        for(int &p:offer)p=int(random(rng,16));
        return {true,"Landscape ready.",true};
    }
    if(!started)return {false,"Start a landscape first."};
    if(op=="hearthlands_undo") {
        if(undo.isEmpty())return {false,"No placement to undo."};
        auto previous=undo;int record=best;if(!load(previous,false))return {false,"Undo could not be restored."};best=std::max(best,record);return {true,"Placement undone."};
    }
    if(op!="hearthlands_place")return {false,"Unknown landscape action."};
    if(!integer(v["cell"],0,90)||!integer(v["slot"],0,2)||!integer(v["rotation"],0,5))return {false,"Choose a tile and an empty neighboring space."};
    int cell=v["cell"].toInt(),slot=v["slot"].toInt(),rotation=v["rotation"].toInt();auto p=preview(cell,slot,rotation);
    if(!p["legal"].toBool())return {false,"Choose an empty space beside the landscape."};
    undo=json(false);board[cell]={offer[slot],rotation};placed++;score+=p["points"].toInt();completed+=p["completed"].toInt();offer[slot]=int(random(rng,16));
    auto groups=regions();
    for(size_t i=0;i<goals.size();i++)if(groups[goals[i].terrain]>=goals[i].target){
        std::vector<int> choices;for(int terrain=0;terrain<4;terrain++){bool used=false;for(size_t j=0;j<goals.size();j++)if(j!=i&&goals[j].terrain==terrain)used=true;if(!used)choices.push_back(terrain);}
        goals[i].terrain=choices[random(rng,quint32(choices.size()))];goals[i].target=groups[goals[i].terrain]+2+int(random(rng,3));
    }
    if(placed==40)best=std::max(best,score);
    return {true,placed==40?"Landscape complete.":"Tile placed.",placed==40};
}
QJsonObject Hearthlands::json(bool includeUndo) const {
    QJsonArray tiles,offers,objectives;for(auto t:board)tiles.append(QJsonArray{t.pattern,t.rotation});for(int p:offer)offers.append(p);for(auto g:goals)objectives.append(QJsonArray{g.terrain,g.target});
    QJsonObject out{{"started",started},{"seed",double(seed)},{"rng",double(rng)},{"revision",revision},{"placed",placed},{"score",score},{"best",best},{"completed",completed},{"board",tiles},{"offer",offers},{"goals",objectives}};
    if(includeUndo)out["undo"]=undo;
    return out;
}
QJsonObject Hearthlands::view() const {
    auto out=json();out.remove("undo");QJsonArray tiles,goalsView;auto groups=regions();
    for(int i=0;i<91;i++){auto [q,r]=coordinate(i);QJsonArray edges;for(int s=0;s<6;s++)edges.append(board[i].pattern<0?-1:edge(board[i].pattern,board[i].rotation,s));tiles.append(QJsonObject{{"q",q},{"r",r},{"edges",edges},{"legal",legal(i)}});}
    for(auto g:goals)goalsView.append(QJsonObject{{"terrain",g.terrain},{"target",g.target},{"progress",groups[g.terrain]}});
    out["cells"]=tiles;out["objectives"]=goalsView;out["canUndo"]=!undo.isEmpty();out["finished"]=placed==40;return out;
}
bool Hearthlands::load(const QJsonObject &v,bool allowUndo) {
    Hearthlands n;
    if(!v["started"].isBool()||!seedValid(v["seed"])||!seedValid(v["rng"])||!integer(v["revision"],0,1000000000)||!integer(v["placed"],0,40)||!integer(v["score"],0,1000000)||!integer(v["best"],0,1000000)||!integer(v["completed"],0,120))return false;
    n.started=v["started"].toBool();n.seed=quint32(v["seed"].toDouble());n.rng=quint32(v["rng"].toDouble());n.revision=v["revision"].toInt();n.placed=v["placed"].toInt();n.score=v["score"].toInt();n.best=v["best"].toInt();n.completed=v["completed"].toInt();
    if(!v["board"].isArray()||v["board"].toArray().size()!=91||!v["offer"].isArray()||v["offer"].toArray().size()!=3||!v["goals"].isArray()||v["goals"].toArray().size()!=3)return false;
    int count=0;for(int i=0;i<91;i++){std::vector<int> a;if(!ints(v["board"].toArray()[i],a,-1,15,2,2)||a[1]<0||a[1]>5)return false;n.board[i]={a[0],a[1]};count+=a[0]>=0;}
    if(count!=(n.started?n.placed+1:0)||(!n.started&&(n.placed||n.score||n.completed)))return false;
    if(n.started&&n.board[index(0,0)].pattern!=2)return false;
    // All placed tiles must remain connected to the initial meadow.
    if(n.started){QSet<int> seen{index(0,0)};std::vector<int> pending{index(0,0)};for(size_t i=0;i<pending.size();i++)for(int s=0;s<6;s++){int b=neighbor(pending[i],s);if(b>=0&&n.board[b].pattern>=0&&!seen.contains(b)){seen.insert(b);pending.push_back(b);}}if(int(pending.size())!=count)return false;}
    for(int i=0;i<3;i++){
        const auto p=v["offer"].toArray()[i];if(!integer(p,0,15))return false;n.offer[i]=p.toInt();std::vector<int> g;
        if(!ints(v["goals"].toArray()[i],g,0,95,2,2)||g[0]>3||g[1]<2)return false;
        n.goals[i]={g[0],g[1]};
    }
    if(allowUndo){if(!v["undo"].isObject())return false;n.undo=v["undo"].toObject();if(!n.undo.isEmpty()){Hearthlands previous;if(!previous.load(n.undo,false)||!previous.started||previous.seed!=n.seed||previous.placed!=n.placed-1)return false;}}
    *this=n;return true;
}
