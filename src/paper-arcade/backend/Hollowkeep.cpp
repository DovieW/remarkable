// SPDX-License-Identifier: GPL-2.0-or-later
#include "Hollowkeep.h"
#include <QSet>
using namespace GameCommon;

const std::array<Hollowkeep::Card,24> Hollowkeep::cards{{
    {"Strike","hit",1,6,1},{"Guard","block",1,5,0},{"Spark","burn",1,4,4},{"Dash","move",0,0,3},
    {"Bash","push",1,4,1},{"Pierce","pierce",1,8,1},{"Cleave","area",2,7,1},{"Fortify","block",2,12,0},
    {"Mend","heal",1,5,0},{"Insight","draw",1,2,0},{"Lunge","lunge",1,7,3},{"Frost","stun",1,3,4},
    {"Wildfire","firearea",2,6,3},{"Backstep","retreat",0,3,2},{"Quickshot","hit",0,3,4},{"Chain Bolt","chain",2,6,4},
    {"Ward","block",0,3,0},{"Crushing Blow","hit",2,13,1},{"Siphon","drain",2,7,3},{"Whirlwind","area",1,5,1},
    {"Shove","push",0,0,1},{"Focus","energy",0,1,0},{"Second Wind","drawblock",1,4,0},{"Blink","blink",1,0,4}
}};
const QStringList Hollowkeep::relicNames{"Iron Heart","Oak Shield","Lantern","Wayfarer Boots","Ruby Thread","Whetstone","Pocket Watch","Cinder Stone"};
const QStringList Hollowkeep::relicDescriptions{"+8 maximum health; heal 8","Begin encounters with 4 block","Draw an extra opening card","+1 movement each turn","Heal 2 after each encounter","Attacks deal +1 damage","+1 energy on opening turns","Burn cards apply +1 burn"};
bool Hollowkeep::relic(int id) const {return std::find(relics.begin(),relics.end(),id)!=relics.end();}
int Hollowkeep::enemyAt(int cell) const {for(size_t i=0;i<enemies.size();i++)if(enemies[i].hp>0&&enemies[i].pos==cell)return int(i);return -1;}
int Hollowkeep::power(int code) const {
    int p=cards[code%100].power;QString effect=cards[code%100].effect;
    if(code>=100)p+=effect=="energy"||effect=="draw"?1:2;
    if(relic(5)&&QStringList{"hit","burn","push","pierce","area","lunge","stun","firearea","chain","drain"}.contains(effect)&&p>0)p++;
    return p;
}
bool Hollowkeep::sight(int a,int b) const {
    int x=a%9,y=a/9,bx=b%9,by=b/9,dx=std::abs(bx-x),dy=-std::abs(by-y),sx=x<bx?1:-1,sy=y<by?1:-1,error=dx+dy;
    while(x!=bx||y!=by){int twice=error*2;if(twice>=dy){error+=dy;x+=sx;}if(twice<=dx){error+=dx;y+=sy;}if(board[y*9+x]==1)return false;}return true;
}
std::vector<int> Hollowkeep::path(int target,int limit) const {
    if(target<0||target>=81||target==pos||board[target]||!seen[target]||enemyAt(target)>=0)return {};
    std::array<int,81> previous,dist;previous.fill(-1);dist.fill(-1);dist[pos]=0;std::vector<int> queue{pos};
    for(size_t i=0;i<queue.size();i++)if(dist[queue[i]]<limit)for(int p:adjacent(queue[i],9))if(dist[p]<0&&!board[p]&&seen[p]&&enemyAt(p)<0){dist[p]=dist[queue[i]]+1;previous[p]=queue[i];queue.push_back(p);}
    if(dist[target]<0)return {};
    std::vector<int> result;for(int p=target;p!=pos;p=previous[p])result.push_back(p);std::reverse(result.begin(),result.end());return result;
}
std::vector<int> Hollowkeep::moves() const {
    std::vector<int> out;if(phase!="explore"&&phase!="combat")return out;
    for(int p=0;p<81;p++)if(!path(p,phase=="combat"?movement:81).empty())out.push_back(p);
    return out;
}
std::vector<int> Hollowkeep::targets(int slot) const {
    if(phase!="combat"||slot<0||slot>=int(hand.size()))return {};
    int code=hand[slot];auto c=cards[code%100];if(energy<c.cost)return {};QString effect=c.effect;std::vector<int> out;
    if(c.range==0)return {pos};
    int range=c.range+((code>=100&&(effect=="move"||effect=="retreat"||effect=="blink"))?1:0);
    for(int p=0;p<81;p++){
        if(!seen[p]||board[p]||p==pos||distance(pos,p,9)>range)continue;
        if(effect=="blink"){if(enemyAt(p)<0)out.push_back(p);continue;}
        if(effect=="move"||effect=="retreat"){if(!path(p,range).empty())out.push_back(p);continue;}
        int e=enemyAt(p);if(e<0||!enemies[e].active||!sight(pos,p))continue;
        if(effect=="lunge"&&distance(pos,p,9)>1){bool landing=false;for(int q:adjacent(p,9))if(!path(q,range-1).empty())landing=true;if(!landing)continue;}
        out.push_back(p);
    }return out;
}
void Hollowkeep::draw(int count) {
    while(count-->0&&hand.size()<10){
        if(drawPile.empty()){drawPile=discard;discard.clear();for(int i=int(drawPile.size())-1;i>0;i--)std::swap(drawPile[i],drawPile[random(rng,quint32(i+1))]);}
        if(drawPile.empty())break;
        hand.push_back(drawPile.back());drawPile.pop_back();
    }
}
void Hollowkeep::beginBattle() {
    phase="combat";round=1;block=relic(1)?4:0;energy=3+(relic(6)?1:0);movement=2+(relic(3)?1:0);hand.clear();discard=deck;drawPile.clear();exhaust.clear();draw(relic(2)?6:5);telegraph();
}
void Hollowkeep::reveal() {
    for(int p=0;p<81;p++)if(distance(pos,p,9)<=3&&(sight(pos,p)||distance(pos,p,9)<=1))seen[p]=1;
    bool active=false;for(auto &e:enemies)if(e.hp>0){if(seen[e.pos]&&distance(pos,e.pos,9)<=4&&sight(pos,e.pos))e.active=true;active|=e.active;}
    if(active&&phase=="explore")beginBattle();
}
void Hollowkeep::telegraph() {
    for(auto &e:enemies){e.intent.clear();if(!e.active||e.hp<=0||e.stun)continue;
        int range=e.type==1||e.type==5?4:e.type==2?3:e.type==6?4:1;
        if(distance(e.pos,pos,9)>range||!sight(e.pos,pos))continue;
        if(e.type==6){e.intent.push_back(pos);if(e.hp<=24)for(int p:adjacent(pos,9))if(!board[p])e.intent.push_back(p);}
        else e.intent.push_back(pos);
    }
}
void Hollowkeep::generateFloor() {
    board.fill(1);seen.fill(0);objects.fill(0);enemies.clear();key=false;phase="explore";
    for(int y=1;y<8;y++)for(int x=1;x<8;x++)board[y*9+x]=0;
    for(int y=1;y<8;y++)if(y!=2&&y!=6)board[y*9+4]=1;
    for(int x=1;x<8;x++)if(x!=2&&x!=6)board[36+x]=1;
    bool mirror=random(rng,2);auto cell=[&](int p){return mirror?p/9*9+8-p%9:p;};
    pos=cell(64);objects[cell(16)]=1;objects[cell(20)]=2;objects[cell(56)]=3;if(floor==2)objects[cell(60)]=4;
    static constexpr int health[]={8,7,11,10,6,9,48};
    for(int p:{57,61,19,15}){
        bool elite=p==15;int type=elite?(floor==3?6:floor+1):int(random(rng,6));int healthValue=health[type]+(elite&&type!=6?8:0)+(floor-1)*2;
        if(difficulty=="relaxed")healthValue=(healthValue*3+3)/4;
        enemies.push_back({cell(p),healthValue,type,0,0,false,elite,{}});
    }
    shop.clear();while(shop.size()<3){int c=int(random(rng,24));if(std::find(shop.begin(),shop.end(),c)==shop.end())shop.push_back(c);}
    shopRelic=-1;for(int tries=0;tries<16;tries++){int r=int(random(rng,8));if(!relic(r)){shopRelic=r;break;}}
    rewards.clear();report.clear();reveal();
}
void Hollowkeep::acquireRelic(int id){if(id<0||id>7||relic(id))return;relics.push_back(id);if(shopRelic==id)shopRelic=-1;if(id==0){maxHp+=8;hp=std::min(maxHp,hp+8);}report.append("Found "+relicNames[id]);}
void Hollowkeep::chooseRewards(){rewards.clear();while(rewards.size()<3){int c=int(random(rng,24));if(std::find(rewards.begin(),rewards.end(),c)==rewards.end())rewards.push_back(c);}}
void Hollowkeep::finishEnemies() {
    bool killed=false,boss=false;
    for(auto e:enemies)if(e.hp<=0){killed=true;score+=e.elite?50:15;gold+=e.elite?20:12;if(e.elite){key=true;boss=e.type==6;if(!boss){for(int i=0;i<8;i++){int r=int(random(rng,8));if(!relic(r)){acquireRelic(r);break;}}}}}
    enemies.erase(std::remove_if(enemies.begin(),enemies.end(),[](const Enemy &e){return e.hp<=0;}),enemies.end());
    if(hp<=0){hp=0;phase="lost";best=std::max(best,score);return;}
    if(boss){phase="won";score+=hp*5;best=std::max(best,score);return;}
    if(killed&&std::none_of(enemies.begin(),enemies.end(),[](const Enemy &e){return e.active;})){phase="reward";if(relic(4))hp=std::min(maxHp,hp+2);chooseRewards();}
    while(report.size()>5)report.removeFirst();
}
void Hollowkeep::hurtEnemy(int i,int amount,bool piercing){if(i<0||i>=int(enemies.size()))return;auto &e=enemies[i];if(!piercing&&e.type==3)amount=std::max(0,amount-2);e.hp=std::max(0,e.hp-amount);}
void Hollowkeep::pushEnemy(int i) {
    if(i<0||i>=int(enemies.size())||enemies[i].hp<=0)return;
    auto &e=enemies[i];int dx=e.pos%9-pos%9,dy=e.pos/9-pos/9,delta=std::abs(dx)>std::abs(dy)?(dx>0?1:-1):(dy>0?9:-9),target=shifted(e.pos,delta,9);
    if(target<0||board[target]||enemyAt(target)>=0)hurtEnemy(i,2,true);else e.pos=target;e.stun=1;e.intent.clear();
}
GameResult Hollowkeep::command(const QJsonObject &v){auto next=*this;auto r=next.apply(v);if(r.ok){next.revision=revision+1;*this=next;}return r;}
GameResult Hollowkeep::apply(const QJsonObject &v) {
    auto op=v["op"].toString();
    if(op=="hollowkeep_new") {
        if(!seedValid(v["seed"])||!levelValid(v["difficulty"].toString())||!QStringList{"vanguard","ember","shade"}.contains(v["starter"].toString()))return {false,"Choose a valid dungeon setup."};
        int record=best;*this=Hollowkeep();best=record;seed=rng=quint32(v["seed"].toDouble());difficulty=v["difficulty"].toString();starter=v["starter"].toString();hp=maxHp=difficulty=="relaxed"?40:30;
        deck=starter=="vanguard"?std::vector<int>{0,0,0,0,1,1,1,4,10,21}:starter=="ember"?std::vector<int>{2,2,2,0,1,1,1,11,16,21}:std::vector<int>{0,0,14,14,1,1,3,13,10,21};
        generateFloor();return {true,"Dungeon ready.",true};
    }
    if(phase=="idle"||phase=="won"||phase=="lost")return {false,"Start a new dungeon to play."};
    if(op=="hollowkeep_reward") {
        if(phase!="reward"||!integer(v["choice"],-1,2))return {false,"Choose a reward or skip."};
        int choice=v["choice"].toInt();
        if(choice>=0){if(deck.size()>=40)return {false,"Your deck is full. Skip this reward."};deck.push_back(rewards[choice]);}
        rewards.clear();phase="explore";reveal();return {true,"Reward saved.",true};
    }
    if(op=="hollowkeep_move") {
        if((phase!="explore"&&phase!="combat")||!integer(v["target"],0,80))return {false,"Choose a highlighted floor space."};
        auto route=path(v["target"].toInt(),phase=="combat"?movement:81);if(route.empty())return {false,"That space is not reachable."};
        bool fighting=phase=="combat";for(int p:route){pos=p;if(fighting)movement--;reveal();if(!fighting&&phase=="combat")break;}
        return {true,"Movement saved."};
    }
    if(op=="hollowkeep_interact") {
        if(phase!="explore"||!integer(v["target"],0,80))return {false,"Clear nearby enemies before using this place."};
        int p=v["target"].toInt();
        if(!seen[p]||distance(pos,p,9)>1||objects[p]==0)return {false,"Move beside this place first."};
        int object=objects[p];auto choice=v["choice"].toString();
        if(object==1){if(!key)return {false,"Defeat this floor's guardian to open the stairs."};if(floor>=3)return {false,"Defeat the Warden to escape."};floor++;generateFloor();return {true,"Descended to the next floor.",true};}
        if(object==2){gold+=20;objects[p]=0;for(int i=0;i<16;i++){int r=int(random(rng,8));if(!relic(r)){acquireRelic(r);break;}}return {true,"Treasure collected."};}
        if(object==3){
            if(choice=="heal")hp=std::min(maxHp,hp+10);
            else if(choice=="upgrade"&&integer(v["card"],0,int(deck.size())-1)&&deck[v["card"].toInt()]<100)deck[v["card"].toInt()]+=100;
            else return {false,"Choose healing or an unupgraded card."};
            objects[p]=0;return {true,"Rested."};
        }
        if(object==4){
            if(choice=="card"&&integer(v["card"],0,2)&&shop[v["card"].toInt()]>=0&&gold>=20&&deck.size()<40){deck.push_back(shop[v["card"].toInt()]);shop[v["card"].toInt()]=-1;gold-=20;}
            else if(choice=="relic"&&shopRelic>=0&&!relic(shopRelic)&&gold>=35){acquireRelic(shopRelic);shopRelic=-1;gold-=35;}
            else if(choice=="remove"&&integer(v["card"],0,int(deck.size())-1)&&deck.size()>5&&gold>=15){deck.erase(deck.begin()+v["card"].toInt());gold-=15;}
            else return {false,"Choose an available purchase you can afford."};
            return {true,"Purchase saved."};
        }
    }
    if(op=="hollowkeep_play") {
        if(!integer(v["slot"],0,int(hand.size())-1)||!integer(v["target"],0,80))return {false,"Choose a card and its highlighted target."};
        int slot=v["slot"].toInt(),target=v["target"].toInt();auto valid=targets(slot);if(std::find(valid.begin(),valid.end(),target)==valid.end())return {false,"That card cannot be played there."};
        int code=hand[slot],value=power(code),e=enemyAt(target);auto c=cards[code%100];QString effect=c.effect;energy-=c.cost;hand.erase(hand.begin()+slot);
        if(effect=="block")block+=value;
        else if(effect=="heal")hp=std::min(maxHp,hp+value);
        else if(effect=="draw")draw(value);
        else if(effect=="energy")energy+=value;
        else if(effect=="drawblock"){block+=value;draw(1);}
        else if(effect=="move"||effect=="blink"||effect=="retreat"){pos=target;if(effect=="retreat")block+=value;reveal();}
        else {
            if(effect=="lunge"&&distance(pos,target,9)>1){int landing=-1,length=100;for(int p:adjacent(target,9)){auto route=path(p,c.range-1);if(!route.empty()&&int(route.size())<length){landing=p;length=int(route.size());}}if(landing<0)return {false,"No safe landing for Lunge."};pos=landing;reveal();}
            if(effect=="area"||effect=="firearea"){for(size_t i=0;i<enemies.size();i++)if(enemies[i].active&&distance(pos,enemies[i].pos,9)<=c.range&&sight(pos,enemies[i].pos)){hurtEnemy(int(i),value);if(effect=="firearea")enemies[i].burn+=2+(relic(7)?1:0);}}
            else {hurtEnemy(e,value,effect=="pierce");if(effect=="push")pushEnemy(e);if(effect=="burn")enemies[e].burn+=2+(relic(7)?1:0);if(effect=="stun"){enemies[e].stun=1;enemies[e].intent.clear();}if(effect=="drain")hp=std::min(maxHp,hp+3);if(effect=="chain")for(size_t i=0;i<enemies.size();i++)if(int(i)!=e&&enemies[i].active&&distance(target,enemies[i].pos,9)<=2)hurtEnemy(int(i),value/2);}
        }
        // A resolving draw card is not in the discard until its effect ends.
        if(effect=="heal"||effect=="energy")exhaust.push_back(code);else discard.push_back(code);
        finishEnemies();return {true,"Card played.",phase!="combat"};
    }
    if(op!="hollowkeep_end"||phase!="combat")return {false,"That action is not available now."};
    report.clear();int before=hp;
    for(auto &e:enemies)if(e.active&&e.hp>0){
        if(e.burn){e.hp=std::max(0,e.hp-e.burn);e.burn--;}
        if(e.hp==0)continue;
        if(e.stun){e.stun--;continue;}
        if(std::find(e.intent.begin(),e.intent.end(),pos)!=e.intent.end()){
            int hit=e.type==6?(e.hp<=24?5:4):e.type==2?5:e.type==4?2:3,absorbed=std::min(block,hit);block-=absorbed;hp=std::max(0,hp-hit+absorbed);
        }
        if(hp==0)break;
        for(int stepCount=0;stepCount<(e.type==4?2:1);stepCount++){
            if(distance(e.pos,pos,9)<=1)break;
            int destination=e.pos,bestDistance=distance(e.pos,pos,9);
            for(int p:adjacent(e.pos,9))if(!board[p]&&p!=pos&&enemyAt(p)<0&&distance(p,pos,9)<bestDistance){destination=p;bestDistance=distance(p,pos,9);}
            e.pos=destination;
        }
    }
    finishEnemies();report.append(before==hp?"No health lost":QString("Lost %1 health").arg(before-hp));if(phase!="combat")return {true,"Encounter resolved.",true};
    discard.insert(discard.end(),hand.begin(),hand.end());hand.clear();round++;block=0;energy=3;movement=2+(relic(3)?1:0);draw(5);reveal();telegraph();return {true,"Next turn ready."};
}
QJsonObject Hollowkeep::cardInfo(int code) const {
    const auto &c=cards[code%100];QString effect=c.effect,detail;int p=power(code),range=c.range+((code>=100&&(effect=="move"||effect=="retreat"||effect=="blink"))?1:0);
    if(effect=="block")detail=QString("Gain %1 block").arg(p);
    else if(effect=="heal")detail=QString("Heal %1 · exhaust").arg(p);
    else if(effect=="energy")detail=QString("Gain %1 energy · exhaust").arg(p);
    else if(effect=="draw")detail=QString("Draw %1 cards").arg(p);
    else if(effect=="drawblock")detail=QString("%1 block · draw 1").arg(p);
    else if(effect=="move"||effect=="blink"||effect=="retreat")detail=QString("%1 up to %2%3").arg(effect=="blink"?"Teleport":"Move").arg(range).arg(effect=="retreat"?QString(" · %1 block").arg(p):"");
    else {detail=QString("%1 damage · range %2").arg(p).arg(range);if(effect=="push")detail+=" · push + interrupt";if(effect=="burn"||effect=="firearea")detail+=QString(" · %1 burn").arg(2+(relic(7)?1:0));if(effect=="stun")detail+=" · stun";if(effect=="area"||effect=="firearea")detail+=" · all nearby";if(effect=="chain")detail+=" · chain nearby";if(effect=="pierce")detail+=" · ignore armor";if(effect=="drain")detail+=" · heal 3";if(effect=="lunge")detail+=" · close in";}
    return {{"code",code},{"name",QString::fromLatin1(c.name)+(code>=100?" +":"")},{"effect",effect},{"cost",c.cost},{"power",p},{"range",range},{"detail",detail}};
}
QJsonObject Hollowkeep::json() const {
    QJsonArray tiles,fog,places,foes,notes;for(int p:board)tiles.append(p);for(int p:seen)fog.append(p);for(int p:objects)places.append(p);
    for(auto e:enemies)foes.append(QJsonObject{{"pos",e.pos},{"hp",e.hp},{"type",e.type},{"burn",e.burn},{"stun",e.stun},{"active",e.active},{"elite",e.elite},{"intent",array(e.intent)}});
    for(auto s:report)notes.append(s);
    return {{"phase",phase},{"difficulty",difficulty},{"starter",starter},{"seed",double(seed)},{"rng",double(rng)},{"revision",revision},{"floor",floor},{"pos",pos},{"hp",hp},{"maxHp",maxHp},{"energy",energy},{"movement",movement},{"block",block},{"round",round},{"gold",gold},{"score",score},{"best",best},{"key",key},{"board",tiles},{"seen",fog},{"objects",places},{"enemies",foes},{"deck",array(deck)},{"draw",array(drawPile)},{"hand",array(hand)},{"discard",array(discard)},{"exhaust",array(exhaust)},{"relics",array(relics)},{"rewards",array(rewards)},{"shop",array(shop)},{"shopRelic",shopRelic},{"report",notes}};
}
QJsonObject Hollowkeep::view() const {
    auto out=json();QJsonArray handView,deckView,rewardView,shopView,relicView;int i=0;
    for(int c:hand){auto row=cardInfo(c);row["targets"]=array(targets(i++));handView.append(row);}for(int c:deck)deckView.append(cardInfo(c));for(int c:rewards)rewardView.append(cardInfo(c));for(int c:shop)shopView.append(c<0?QJsonObject():cardInfo(c));
    for(int r:relics)relicView.append(QJsonObject{{"name",relicNames[r]},{"detail",relicDescriptions[r]}});
    out["handCards"]=handView;out["deckCards"]=deckView;out["rewardCards"]=rewardView;out["shopCards"]=shopView;out["relicCards"]=relicView;out["moves"]=array(moves());
    out["shopRelicName"]=shopRelic>=0?relicNames[shopRelic]:"Sold out";out["shopRelicDetail"]=shopRelic>=0?relicDescriptions[shopRelic]:"";return out;
}
bool Hollowkeep::load(const QJsonObject &v) {
    Hollowkeep n;auto phaseValue=v["phase"].toString();
    if(!QStringList{"idle","explore","combat","reward","won","lost"}.contains(phaseValue)||!levelValid(v["difficulty"].toString())||!QStringList{"vanguard","ember","shade"}.contains(v["starter"].toString())||!seedValid(v["seed"])||!seedValid(v["rng"])||!v["key"].isBool())return false;
    const std::vector<std::tuple<const char*,int,int>> fields{{"revision",0,1000000000},{"floor",1,3},{"pos",0,80},{"hp",0,48},{"maxHp",30,48},{"energy",0,30},{"movement",0,3},{"block",0,1000},{"round",1,1000000},{"gold",0,10000},{"score",0,1000000},{"best",0,1000000},{"shopRelic",-1,7}};
    for(auto [name,lo,hi]:fields)if(!integer(v[name],lo,hi))return false;
    n.phase=phaseValue;n.difficulty=v["difficulty"].toString();n.starter=v["starter"].toString();n.seed=quint32(v["seed"].toDouble());n.rng=quint32(v["rng"].toDouble());n.key=v["key"].toBool();
    n.revision=v["revision"].toInt();n.floor=v["floor"].toInt();n.pos=v["pos"].toInt();n.hp=v["hp"].toInt();n.maxHp=v["maxHp"].toInt();n.energy=v["energy"].toInt();n.movement=v["movement"].toInt();n.block=v["block"].toInt();n.round=v["round"].toInt();n.gold=v["gold"].toInt();n.score=v["score"].toInt();n.best=v["best"].toInt();n.shopRelic=v["shopRelic"].toInt();
    std::vector<int> a,b,c;if(!ints(v["board"],a,0,1,81,81)||!ints(v["seen"],b,0,1,81,81)||!ints(v["objects"],c,0,4,81,81))return false;std::copy(a.begin(),a.end(),n.board.begin());std::copy(b.begin(),b.end(),n.seen.begin());std::copy(c.begin(),c.end(),n.objects.begin());
    if(n.hp>n.maxHp||(n.phase!="idle"&&(n.board[n.pos]||!n.seen[n.pos]))||(n.phase=="lost"&&n.hp!=0)||(n.phase!="lost"&&n.hp==0))return false;
    auto readCards=[&](const char *name,std::vector<int> &out,int max){if(!ints(v[name],out,0,123,0,max))return false;for(int code:out)if(code%100>=24)return false;return true;};
    if(!readCards("deck",n.deck,40)||!readCards("draw",n.drawPile,40)||!readCards("hand",n.hand,10)||!readCards("discard",n.discard,40)||!readCards("exhaust",n.exhaust,40)||!readCards("rewards",n.rewards,3)||!ints(v["relics"],n.relics,0,7,0,8)||!ints(v["shop"],n.shop,-1,23,0,3))return false;
    QSet<int> uniqueRelics;for(int r:n.relics){if(uniqueRelics.contains(r))return false;uniqueRelics.insert(r);}
    if(n.phase!="idle"&&(n.deck.size()<5||n.shop.size()!=3))return false;
    if(n.phase=="reward"&&n.rewards.size()!=3)return false;
    if(n.phase=="combat"){auto expected=n.deck,actual=n.hand;actual.insert(actual.end(),n.drawPile.begin(),n.drawPile.end());actual.insert(actual.end(),n.discard.begin(),n.discard.end());actual.insert(actual.end(),n.exhaust.begin(),n.exhaust.end());std::sort(expected.begin(),expected.end());std::sort(actual.begin(),actual.end());if(expected!=actual)return false;}
    if(!v["enemies"].isArray()||v["enemies"].toArray().size()>4)return false;
    QSet<int> positions;
    for(auto item:v["enemies"].toArray()){
        auto e=item.toObject();Enemy foe;
        if(!integer(e["pos"],0,80)||!integer(e["hp"],1,60)||!integer(e["type"],0,6)||!integer(e["burn"],0,100)||!integer(e["stun"],0,1)||!e["active"].isBool()||!e["elite"].isBool()||!ints(e["intent"],foe.intent,0,80,0,5))return false;
        foe.pos=e["pos"].toInt();foe.hp=e["hp"].toInt();foe.type=e["type"].toInt();foe.burn=e["burn"].toInt();foe.stun=e["stun"].toInt();foe.active=e["active"].toBool();foe.elite=e["elite"].toBool();
        if(n.board[foe.pos]||foe.pos==n.pos||positions.contains(foe.pos)||(foe.type==6&&!foe.elite))return false;
        positions.insert(foe.pos);n.enemies.push_back(foe);
    }
    if(n.phase=="combat"&&std::none_of(n.enemies.begin(),n.enemies.end(),[](const Enemy &e){return e.active;}))return false;
    if(!v["report"].isArray()||v["report"].toArray().size()>5)return false;
    for(auto item:v["report"].toArray()){if(!item.isString()||item.toString().size()>100)return false;n.report.append(item.toString());}
    *this=n;return true;
}
