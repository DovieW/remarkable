// SPDX-License-Identifier: GPL-2.0-or-later
#include "Yahtzee.h"
#include <numeric>
using namespace GameCommon;

int Yahtzee::filled() const {return int(std::count_if(scores.begin(),scores.end(),[](int s){return s>=0;}));}
int Yahtzee::upper() const {int sum=0;for(int i=0;i<6;i++)sum+=std::max(0,scores[i]);return sum;}
int Yahtzee::total() const {int sum=100*bonuses+(upper()>=63?35:0);for(int s:scores)sum+=std::max(0,s);return sum;}
bool Yahtzee::five() const {return dice[0]>0&&std::all_of(dice.begin(),dice.end(),[&](int n){return n==dice[0];});}
bool Yahtzee::permitted(int category) const {
    if(!started||rolls==0||category<0||category>=13||scores[category]>=0||filled()==13)return false;
    if(!five()||scores[11]<0)return true;
    // Hasbro C2406: matching upper, then 3/4-kind, then other lower boxes.
    if(scores[dice[0]-1]<0)return category==dice[0]-1;
    if(scores[6]<0||scores[7]<0)return category==6||category==7;
    for(int i=6;i<13;i++)if(scores[i]<0)return category>=6;
    return category<6; // Only unmatched upper boxes remain: score zero.
}
int Yahtzee::score(int category) const {
    if(category<0||category>=13||rolls==0)return 0;
    std::array<int,7> count{};int sum=0;for(int n:dice){count[n]++;sum+=n;}
    int largest=*std::max_element(count.begin()+1,count.end());
    bool joker=five()&&scores[11]>=0;
    if(category<6)return count[category+1]*(category+1);
    if(category==6||category==7)return largest>=(category==6?3:4)?sum:0;
    if(category==8)return joker||(largest==3&&std::find(count.begin()+1,count.end(),2)!=count.end())?25:0;
    if(category==9||category==10){if(joker)return category==9?30:40;int run=0,longest=0;for(int i=1;i<=6;i++){run=count[i]?run+1:0;longest=std::max(longest,run);}return longest>=(category==9?4:5)?(category==9?30:40):0;}
    if(category==11)return largest==5?50:0;
    return sum;
}
GameResult Yahtzee::command(const QJsonObject &v){auto n=*this;auto r=n.apply(v);if(r.ok){n.revision=revision+1;*this=n;}return r;}
GameResult Yahtzee::apply(const QJsonObject &v) {
    auto op=v["op"].toString();
    if(op=="yahtzee_new") {
        if(!seedValid(v["seed"]))return {false,"Choose a valid game seed."};
        int record=best;*this=Yahtzee();best=record;started=true;seed=rng=quint32(v["seed"].toDouble());return {true,"Game ready.",true};
    }
    if(!started)return {false,"Start a game first."};
    if(op=="yahtzee_undo") {
        if(undo.isEmpty())return {false,"A score can only be undone before the next roll."};
        auto previous=undo;if(!load(previous,false))return {false,"Undo could not be restored."};return {true,"Score undone."};
    }
    if(filled()==13)return {false,"This scorecard is complete."};
    if(op=="yahtzee_hold") {
        if(rolls==0||!integer(v["die"],0,4))return {false,"Roll the dice first."};
        int die=v["die"].toInt();held[die]=!held[die];return {true,""};
    }
    if(op=="yahtzee_roll") {
        if(rolls>=3||std::all_of(held.begin(),held.end(),[](bool h){return h;}))return {false,"Choose a scoring category."};
        undo={};for(int i=0;i<5;i++)if(!held[i])dice[i]=1+int(ClassicsCommon::random(rng,6));rolls++;return {true,""};
    }
    if(op=="yahtzee_score") {
        if(!integer(v["category"],0,12))return {false,"Choose a scoring category."};
        int category=v["category"].toInt();
        if(!permitted(category))return {false,rolls==0?"Roll the dice first.":"That category is filled or unavailable under the extra-Yahtzee rules."};
        undo=json(false);int points=score(category);if(five()&&scores[11]==50)bonuses++;scores[category]=points;held.fill(false);
        bool complete=filled()==13;
        if(complete)best=std::max(best,total());else {rolls=0;dice.fill(0);}
        return {true,complete?"Scorecard complete.":"",complete};
    }
    return {false,"Unknown Yahtzee action."};
}
QJsonObject Yahtzee::json(bool includeUndo) const {
    QJsonArray d,h,s;for(int n:dice)d.append(n);for(bool b:held)h.append(b);for(int n:scores)s.append(n);
    QJsonObject v{{"started",started},{"seed",double(seed)},{"rng",double(rng)},{"revision",revision},{"rolls",rolls},{"bonuses",bonuses},{"best",best},{"dice",d},{"held",h},{"scores",s}};
    if(includeUndo)v["undo"]=undo;
    return v;
}
QJsonObject Yahtzee::view() const {
    auto v=json(false);v["finished"]=started&&filled()==13;v["turn"]=std::min(13,filled()+1);v["upper"]=upper();v["upperBonus"]=upper()>=63?35:0;v["total"]=total();v["canUndo"]=!undo.isEmpty();return v;
}
bool Yahtzee::load(const QJsonObject &v,bool includeUndo) {
    Yahtzee n;
    if(!ClassicsCommon::metadata(v)||!integer(v["rolls"],0,3)||!integer(v["bonuses"],0,12)||!integer(v["best"],0,1575))return false;
    n.started=v["started"].toBool();n.seed=quint32(v["seed"].toDouble());n.rng=quint32(v["rng"].toDouble());n.revision=v["revision"].toInt();n.rolls=v["rolls"].toInt();n.bonuses=v["bonuses"].toInt();n.best=v["best"].toInt();
    std::vector<int> d,s;if(!ints(v["dice"],d,0,6,5,5)||!ints(v["scores"],s,-1,50,13,13)||!v["held"].isArray()||v["held"].toArray().size()!=5)return false;
    for(int i=0;i<5;i++){if(!v["held"].toArray()[i].isBool()||(n.rolls==0?d[i]!=0:d[i]==0))return false;n.dice[i]=d[i];n.held[i]=v["held"].toArray()[i].toBool();if(n.rolls==0&&n.held[i])return false;}
    for(int i=0;i<13;i++) {
        int a=s[i];n.scores[i]=a;if(a<0)continue;
        if(i<6){if(a>5*(i+1)||a%(i+1))return false;}
        else if(i==6||i==7||i==12){if(a!=0&&(a<5||a>30))return false;}
        else {int full=i==8?25:i==9?30:i==10?40:50;if(a!=0&&a!=full)return false;}
    }
    if((n.bonuses&&(n.scores[11]!=50||n.bonuses>=n.filled()))||(!n.started&&(n.filled()||n.rolls||n.bonuses))||(n.filled()==13&&n.rolls==0))return false;
    if(includeUndo) {
        if(!v["undo"].isObject())return false;
        n.undo=v["undo"].toObject();
        if(!n.undo.isEmpty()) {
            Yahtzee p;if(!p.load(n.undo,false)||!p.started||p.seed!=n.seed||p.rng!=n.rng||p.rolls==0||p.filled()!=n.filled()-1||(n.filled()!=13&&n.rolls!=0))return false;
            int changes=0;for(int i=0;i<13;i++){if(p.scores[i]!=n.scores[i]){if(p.scores[i]!=-1||!p.permitted(i)||p.score(i)!=n.scores[i])return false;changes++;}}
            if(changes!=1||n.bonuses!=p.bonuses+(p.five()&&p.scores[11]==50?1:0))return false;
        }
    }
    *this=n;return true;
}
