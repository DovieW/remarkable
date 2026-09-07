// SPDX-License-Identifier: GPL-2.0-or-later
#include "Mahjong.h"
using namespace GameCommon;

const std::array<Mahjong::Position,144> &Mahjong::layout() {
    static const auto positions=[](){
        std::array<Position,144> p{};int n=0;constexpr int rows[]={12,8,10,12,12,10,8,12};
        for(int y=0;y<8;y++)for(int x=(12-rows[y])/2;x<(12+rows[y])/2;x++)p[n++]={2*x,2*y,0};
        p[n++]={-2,7,0};p[n++]={24,7,0};p[n++]={26,7,0};
        for(int z=1;z<=3;z++)for(int y=z;y<8-z;y++)for(int x=2+z;x<10-z;x++)p[n++]={2*x,2*y,z};
        p[n++]={11,7,4};return p;
    }();return positions;
}
bool Mahjong::free(int tile,const std::array<bool,144> &gone) {
    if(tile<0||tile>=144||gone[tile])return false;
    const auto a=layout()[tile];bool left=false,right=false;
    for(int i=0;i<144;i++)if(i!=tile&&!gone[i]){
        const auto b=layout()[i];
        if(b.z>a.z&&std::abs(b.x-a.x)<2&&std::abs(b.y-a.y)<2)return false;
        if(b.z==a.z&&std::abs(b.y-a.y)<2){left|=b.x==a.x-2;right|=b.x==a.x+2;}
    }
    return !left||!right;
}
std::vector<std::pair<int,int>> Mahjong::clearingOrder(quint32 &rng) {
    // Bound generation. Highest-layer-first avoids stranding an isolated stack.
    for(int attempt=0;attempt<33;attempt++) {
        std::array<bool,144> gone{};std::vector<std::pair<int,int>> order;
        while(order.size()<72) {
            std::vector<int> available;for(int i=0;i<144;i++)if(free(i,gone))available.push_back(i);
            if(available.size()<2)break;
            if(attempt<32)ClassicsCommon::shuffle(available,rng);
            std::stable_sort(available.begin(),available.end(),[](int a,int b){return layout()[a].z>layout()[b].z;});
            int a=available[0],b=available[1];gone[a]=gone[b]=true;order.emplace_back(a,b);
        }
        if(order.size()==72)return order;
    }
    return {};
}
bool Mahjong::blocked() const {
    if(!started||history.size()==72)return false;
    for(int a=0;a<144;a++)if(free(a,removed))for(int b=a+1;b<144;b++)if(free(b,removed)&&matches(faces[a],faces[b]))return false;
    return true;
}
GameResult Mahjong::command(const QJsonObject &v) {auto n=*this;auto r=n.apply(v);if(r.ok){n.revision=revision+1;*this=n;}return r;}
GameResult Mahjong::apply(QJsonObject v) {
    auto op=v["op"].toString();
    if(op=="mahjong_restart"&&started){op="mahjong_new";v["seed"]=double(seed);}
    if(op=="mahjong_new") {
        if(!seedValid(v["seed"]))return {false,"Choose a valid deal seed."};
        *this=Mahjong();seed=rng=quint32(v["seed"].toDouble());
        auto order=clearingOrder(rng);if(order.size()!=72)return {false,"Could not prepare this deal. Choose New Deal."};
        std::vector<std::pair<int,int>> pairs;for(int f=0;f<34;f++){pairs.emplace_back(f,f);pairs.emplace_back(f,f);}
        for(int f=34;f<42;f+=2)pairs.emplace_back(f,f+1);
        ClassicsCommon::shuffle(pairs,rng);
        for(int i=0;i<72;i++){auto [a,b]=pairs[i];if(ClassicsCommon::random(rng,2))std::swap(a,b);faces[order[i].first]=a;faces[order[i].second]=b;}
        started=true;return {true,"Deal ready.",true};
    }
    if(!started)return {false,"Start a deal first."};
    if(op=="mahjong_undo") {
        if(history.empty())return {false,"Nothing to undo."};
        auto [a,b]=history.back();history.pop_back();removed[a]=removed[b]=false;return {true,"Undone."};
    }
    if(op!="mahjong_pair"||!integer(v["a"],0,143)||!integer(v["b"],0,143))return {false,"Choose two matching tiles."};
    int a=v["a"].toInt(),b=v["b"].toInt();
    if(a==b||!free(a,removed)||!free(b,removed)||!matches(faces[a],faces[b]))return {false,"These tiles cannot be removed."};
    history.emplace_back(a,b);removed[a]=removed[b]=true;
    return {true,history.size()==72?"Board cleared.":"",history.size()==72};
}
QJsonObject Mahjong::json() const {
    QJsonArray tiles,undo;for(int f:faces)tiles.append(f);for(auto [a,b]:history)undo.append(QJsonArray{a,b});
    return {{"started",started},{"seed",double(seed)},{"rng",double(rng)},{"revision",revision},{"faces",tiles},{"history",undo}};
}
QJsonObject Mahjong::view() const {
    QJsonArray tiles;
    for(int i=0;i<144;i++){auto p=layout()[i];tiles.append(QJsonObject{{"x",p.x},{"y",p.y},{"z",p.z},{"face",faces[i]},{"removed",removed[i]},{"free",started&&free(i,removed)}});}
    return {{"started",started},{"seed",double(seed)},{"revision",revision},{"tiles",tiles},{"remaining",144-int(history.size())*2},
        {"finished",started&&history.size()==72},{"blocked",blocked()},{"canUndo",!history.empty()}};
}
bool Mahjong::load(const QJsonObject &v) {
    Mahjong n;
    if(!ClassicsCommon::metadata(v)||!v["history"].isArray()||v["history"].toArray().size()>72)return false;
    n.started=v["started"].toBool();n.seed=quint32(v["seed"].toDouble());n.rng=quint32(v["rng"].toDouble());n.revision=v["revision"].toInt();
    std::vector<int> facesIn;if(!ints(v["faces"],facesIn,0,41,144,144))return false;
    std::array<int,42> counts{};for(int i=0;i<144;i++){n.faces[i]=facesIn[i];counts[facesIn[i]]++;}
    if(n.started){for(int i=0;i<42;i++)if(counts[i]!=(i<34?4:1))return false;}
    else if(counts[0]!=144||!v["history"].toArray().isEmpty())return false;
    for(auto row:v["history"].toArray()) {
        std::vector<int> p;if(!ints(row,p,0,143,2,2)||p[0]==p[1]||!free(p[0],n.removed)||!free(p[1],n.removed)||!matches(n.faces[p[0]],n.faces[p[1]]))return false;
        n.history.emplace_back(p[0],p[1]);n.removed[p[0]]=n.removed[p[1]]=true;
    }
    *this=n;return true;
}
