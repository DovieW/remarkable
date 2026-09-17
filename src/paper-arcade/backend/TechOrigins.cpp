// SPDX-License-Identifier: GPL-2.0-or-later
#include "TechOrigins.h"
#include <QFile>
#include <QJsonDocument>
#include <QSet>

namespace {
QJsonArray chapterIds(const QString &storyId,int chapter) {
    const auto chapters=TechOrigins::story(storyId)["chapters"].toArray();
    QJsonArray ids;if(chapter<0||chapter>=chapters.size())return ids;
    for(auto card:chapters[chapter].toObject()["cards"].toArray())ids.append(card.toObject()["id"]);
    return ids;
}
bool subset(const QJsonValue &value,const QJsonArray &allowed) {
    if(!value.isArray()||value.toArray().size()>allowed.size())return false;
    QJsonArray seen;
    for(auto id:value.toArray()){if(!allowed.contains(id)||seen.contains(id))return false;seen.append(id);}
    return true;
}
void reveal(QJsonObject &record,const QJsonValue &id) {
    auto seen=record["seen"].toArray();if(!seen.contains(id))seen.append(id);record["seen"]=seen;
}
}
const QJsonObject &TechOrigins::catalog() {
    static const QJsonObject data=[] {
        QFile file(":/qml/tech-origins/catalog.json");
        if(!file.open(QIODevice::ReadOnly))return QJsonObject();
        return QJsonDocument::fromJson(file.readAll()).object();
    }();
    return data;
}
QJsonObject TechOrigins::story(const QString &id) {
    for(auto entry:catalog()["stories"].toArray())if(entry.toObject()["id"]==id)return entry.toObject();
    return {};
}
QStringList TechOrigins::storyIds() {
    QStringList ids;for(auto entry:catalog()["stories"].toArray())ids.append(entry.toObject()["id"].toString());return ids;
}
bool TechOrigins::ordered(const QJsonArray &ids) {
    const auto milestones=catalog()["milestones"].toObject();
    QSet<QString> seen;
    for(auto id:ids){if(!id.isString()||!milestones.contains(id.toString())||seen.contains(id.toString()))return false;seen.insert(id.toString());}
    // Interval orders: A must precede B only when A's latest defensible date
    // is earlier than B's earliest. Overlap and ties permit either order.
    for(int i=0;i<ids.size();i++)for(int j=i+1;j<ids.size();j++) {
        const auto a=milestones[ids[i].toString()].toObject(),b=milestones[ids[j].toString()].toObject();
        if(a.isEmpty()||b.isEmpty()||a["earliest"].toInt()>b["latest"].toInt())return false;
    }
    return true;
}
QJsonObject TechOrigins::json() const {
    return {{"contentVersion",1},{"revision",revision},{"active",active},{"progress",progress}};
}
QJsonObject TechOrigins::view() const {
    auto result=json();QJsonArray stories;
    for(auto entry:catalog()["stories"].toArray()) {
        auto s=entry.toObject();const auto record=progress[s["id"].toString()].toObject();
        stories.append(QJsonObject{{"id",s["id"]},{"title",s["title"]},{"completed",record["completed"].toArray()},
            {"started",!record["session"].toObject().isEmpty()}});
    }
    result["stories"]=stories;
    // Only small state/IDs cross the socket; prose comes from the local QML resource.
    result["record"]=progress[active].toObject();return result;
}
bool TechOrigins::load(const QJsonObject &value) {
    if(value["contentVersion"]!=1||!GameCommon::integer(value["revision"],0,999999999)||
       !value["active"].isString()||!value["progress"].isObject())return false;
    const auto ids=storyIds();const auto records=value["progress"].toObject();
    if(records.size()>ids.size()||(!value["active"].toString().isEmpty()&&!records.contains(value["active"].toString())))return false;
    for(auto it=records.begin();it!=records.end();++it) {
        if(!ids.contains(it.key())||!it.value().isObject())return false;
        const auto record=it.value().toObject();QJsonArray all;
        for(int c=0;c<4;c++)for(auto id:chapterIds(it.key(),c))all.append(id);
        if(!subset(record["seen"],all)||!subset(record["completed"],QJsonArray{0,1,2,3})||!record["session"].isObject())return false;
        const auto session=record["session"].toObject();
        if(!GameCommon::integer(session["chapter"],0,3)||!GameCommon::seedValid(session["seed"]))return false;
        const auto allowed=chapterIds(it.key(),session["chapter"].toInt());
        if(allowed.size()!=6||!subset(session["order"],allowed)||session["order"].toArray().size()!=6||
           !subset(session["placed"],allowed)||!ordered(session["placed"].toArray())||
           !QStringList{"choose","explain","complete"}.contains(session["phase"].toString()))return false;
        const auto placed=session["placed"].toArray(),order=session["order"].toArray();const int n=placed.size();
        if(n<1||!placed.contains(order[0]))return false;
        for(int i=0;i<n;i++)if(!placed.contains(order[i])||!record["seen"].toArray().contains(order[i]))return false;
        if(session["phase"]=="choose"&&n==6)return false;
        if(session["phase"]=="explain"&&(n<2||session["revealed"]!=order[n-1]))return false;
        if(session["phase"]=="complete"&&(n!=6||!record["completed"].toArray().contains(session["chapter"])))return false;
        for(auto completed:record["completed"].toArray())for(auto id:chapterIds(it.key(),completed.toInt()))
            if(!record["seen"].toArray().contains(id))return false;
    }
    revision=value["revision"].toInt();active=value["active"].toString();progress=records;return true;
}
GameResult TechOrigins::command(const QJsonObject &value) {
    TechOrigins candidate=*this;auto result=candidate.apply(value);
    if(result.ok){if(revision>=999999999)return {false,"Progress limit reached."};candidate.revision=revision+1;*this=candidate;}
    return result;
}
GameResult TechOrigins::apply(const QJsonObject &value) {
    const auto op=value["op"].toString();
    if(op=="tech_origins_start"||op=="tech_origins_resume") {
        const auto id=value["story"].toString();if(story(id).isEmpty())return {false,"Unknown origin story."};
        if(op=="tech_origins_resume") {
            if(!progress.contains(id))return {false,"Choose a chapter first."};
            active=id;return {true,"",true};
        }
        if(!GameCommon::integer(value["chapter"],0,3)||!GameCommon::seedValid(value["seed"]))return {false,"Invalid chapter."};
        auto record=progress[id].toObject();auto old=record["session"].toObject();
        if(!old.isEmpty()&&old["phase"]!="complete"&&value["replace"]!=true)return {false,"Confirm replacing the unfinished chapter."};
        auto cards=chapterIds(id,value["chapter"].toInt());if(cards.size()!=6)return {false,"Chapter content unavailable."};
        std::vector<QString> deck;for(auto card:cards)deck.push_back(card.toString());
        quint32 rng=quint32(value["seed"].toDouble());ClassicsCommon::shuffle(deck,rng);
        QJsonArray order;for(const auto &card:deck)order.append(card);
        if(!record.contains("completed"))record["completed"]=QJsonArray();
        if(!record.contains("seen"))record["seen"]=QJsonArray();
        reveal(record,order[0]);record["session"]=QJsonObject{{"chapter",value["chapter"]},{"seed",value["seed"]},
            {"order",order},{"placed",QJsonArray{order[0]}},{"phase","choose"}};
        progress[id]=record;active=id;return {true,"",true};
    }
    if(active.isEmpty()||value["story"]!=active)return {false,"Origin story changed. Please try again."};
    auto record=progress[active].toObject(),session=record["session"].toObject();
    auto placed=session["placed"].toArray(),order=session["order"].toArray();
    if(op=="tech_origins_place") {
        if(session["phase"]!="choose"||placed.size()>=6||value["card"]!=order[placed.size()]||
           !GameCommon::integer(value["gap"],0,placed.size()))return {false,"The chapter changed. Please try again."};
        placed.insert(value["gap"].toInt(),value["card"]);
        if(!ordered(placed))return {false,""}; // Ordinary wrong guess: no mutation, hint, or error notice.
        session["placed"]=placed;session["phase"]="explain";session["revealed"]=value["card"];reveal(record,value["card"]);
    } else if(op=="tech_origins_continue") {
        if(session["phase"]!="explain")return {false,"The chapter changed. Please try again."};
        session.remove("revealed");session["phase"]=placed.size()==6?"complete":"choose";
        if(placed.size()==6){auto completed=record["completed"].toArray();if(!completed.contains(session["chapter"]))completed.append(session["chapter"]);record["completed"]=completed;}
    } else return {false,"Unknown origin action."};
    record["session"]=session;progress[active]=record;return {true,"",session["phase"]=="complete"};
}
