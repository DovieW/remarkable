// SPDX-License-Identifier: GPL-2.0-or-later
#include "Solitaire.h"
#include <QSet>
using namespace GameCommon;

bool Solitaire::won() const {
    return started&&std::all_of(foundations.begin(),foundations.end(),[](const auto &p){return p.size()==13;});
}
void Solitaire::remember(){history.append(json(false));if(history.size()>256)history.removeFirst();moves++;}
GameResult Solitaire::command(const QJsonObject &v) {
    auto next=*this;auto result=next.apply(v);
    if(result.ok){next.revision=revision+1;*this=next;}return result;
}
GameResult Solitaire::apply(QJsonObject v) {
    auto op=v["op"].toString();
    if(op=="solitaire_restart"&&started){op="solitaire_new";v["seed"]=double(seed);v["draw"]=draw;}
    if(op=="solitaire_new") {
        if(!seedValid(v["seed"])||!integer(v["draw"],1,3)||v["draw"].toInt()==2)return {false,"Choose Draw One or Draw Three."};
        *this=Solitaire();started=true;seed=rng=quint32(v["seed"].toDouble());draw=v["draw"].toInt();
        for(int i=0;i<52;i++)stock.push_back(i);
        ClassicsCommon::shuffle(stock,rng);
        for(int row=0;row<7;row++)for(int col=row;col<7;col++){tableau[col].push_back(stock.back());stock.pop_back();}
        for(int col=0;col<7;col++)down[col]=col;
        return {true,"Deal ready.",true};
    }
    if(!started)return {false,"Start a deal first."};
    if(op=="solitaire_undo") {
        if(history.isEmpty())return {false,"Nothing to undo."};
        auto previous=history.last().toObject();auto keep=history;keep.removeLast();
        if(!load(previous,false))return {false,"Undo could not be restored."};
        history=keep;return {true,"Undone."};
    }
    if(won())return {false,"This deal is complete."};
    if(op=="solitaire_draw") {
        if(stock.empty()&&waste.empty())return {false,"The stock is empty."};
        remember();
        if(stock.empty()){stock.assign(waste.rbegin(),waste.rend());waste.clear();}
        else for(int i=0;i<draw&&!stock.empty();i++){waste.push_back(stock.back());stock.pop_back();}
        return {true,""};
    }
    if(op!="solitaire_move")return {false,"Unknown Solitaire action."};
    const auto from=v["from"].toString(),to=v["to"].toString();
    std::vector<int> *source=nullptr,*destination=nullptr;int start=0,pile=-1;
    if(from=="tableau"&&integer(v["pile"],0,6)&&integer(v["index"],0,51)) {
        pile=v["pile"].toInt();source=&tableau[pile];start=v["index"].toInt();
        if(start<down[pile]||start>=int(source->size()))return {false,"Choose a face-up card."};
        for(int i=start+1;i<int(source->size());i++)if(!follows((*source)[i-1],(*source)[i]))return {false,"That sequence cannot move."};
    } else if(from=="waste") {source=&waste;start=int(waste.size())-1;}
    else if(from=="foundation"&&integer(v["pile"],0,3)){pile=v["pile"].toInt();source=&foundations[pile];start=int(source->size())-1;}
    if(!source||start<0||source->empty())return {false,"Choose a card first."};
    const int card=(*source)[start],count=int(source->size())-start;
    if(to=="tableau"&&integer(v["target"],0,6)) {
        destination=&tableau[v["target"].toInt()];
        if(destination==source||(!destination->empty()&&!follows(destination->back(),card))||(destination->empty()&&rank(card)!=13))return {false,"That card does not fit there."};
    } else if(to=="foundation"&&integer(v["target"],0,3)) {
        int target=v["target"].toInt();destination=&foundations[target];
        if(destination==source||count!=1||suit(card)!=target||rank(card)!=int(destination->size())+1)return {false,"Foundations build by suit, from Ace to King."};
    } else return {false,"Choose a destination pile."};
    remember();destination->insert(destination->end(),source->begin()+start,source->end());source->erase(source->begin()+start,source->end());
    if(from=="tableau"&&down[pile]>0&&int(source->size())==down[pile])down[pile]--;
    return {true,won()?"Deal complete.":"",won()};
}
QJsonObject Solitaire::json(bool includeHistory) const {
    QJsonArray t,f,d;for(const auto &p:tableau)t.append(array(p));for(const auto &p:foundations)f.append(array(p));for(int n:down)d.append(n);
    QJsonObject v{{"started",started},{"seed",double(seed)},{"rng",double(rng)},{"revision",revision},{"draw",draw},{"moves",moves},
        {"tableau",t},{"down",d},{"foundations",f},{"stock",array(stock)},{"waste",array(waste)}};
    if(includeHistory)v["history"]=history;
    return v;
}
QJsonObject Solitaire::view() const {auto v=json(false);v["finished"]=won();v["canUndo"]=!history.isEmpty();return v;}
bool Solitaire::load(const QJsonObject &v,bool includeHistory) {
    Solitaire n;
    if(!ClassicsCommon::metadata(v)||!integer(v["draw"],1,3)||v["draw"].toInt()==2||!integer(v["moves"],0,1000000000))return false;
    n.started=v["started"].toBool();n.seed=quint32(v["seed"].toDouble());n.rng=quint32(v["rng"].toDouble());n.revision=v["revision"].toInt();n.draw=v["draw"].toInt();n.moves=v["moves"].toInt();
    if(!v["tableau"].isArray()||v["tableau"].toArray().size()!=7||!v["foundations"].isArray()||v["foundations"].toArray().size()!=4||!v["down"].isArray()||v["down"].toArray().size()!=7)return false;
    QSet<int> seen;
    auto cards=[&](const QJsonValue &value,std::vector<int> &out){if(!ints(value,out,0,51,0,52))return false;for(int c:out){if(seen.contains(c))return false;seen.insert(c);}return true;};
    if(!cards(v["stock"],n.stock)||!cards(v["waste"],n.waste))return false;
    for(int i=0;i<7;i++) {
        if(!cards(v["tableau"].toArray()[i],n.tableau[i])||!integer(v["down"].toArray()[i],0,6))return false;
        n.down[i]=v["down"].toArray()[i].toInt();
        if(n.down[i]>i||n.down[i]>int(n.tableau[i].size())||(!n.tableau[i].empty()&&n.down[i]==int(n.tableau[i].size())))return false;
        for(int j=n.down[i]+1;j<int(n.tableau[i].size());j++)if(!follows(n.tableau[i][j-1],n.tableau[i][j]))return false;
    }
    for(int i=0;i<4;i++){if(!cards(v["foundations"].toArray()[i],n.foundations[i])||n.foundations[i].size()>13)return false;for(int j=0;j<int(n.foundations[i].size());j++)if(n.foundations[i][j]!=i*13+j)return false;}
    if(seen.size()!=(n.started?52:0)||(!n.started&&n.moves))return false;
    if(includeHistory) {
        if(!v["history"].isArray()||v["history"].toArray().size()>256)return false;
        n.history=v["history"].toArray();int expected=n.moves-n.history.size();
        if(expected<0)return false;
        for(auto item:n.history){Solitaire p;if(!item.isObject()||!p.load(item.toObject(),false)||!p.started||p.seed!=n.seed||p.draw!=n.draw||p.moves!=expected++)return false;}
    }
    *this=n;return true;
}
