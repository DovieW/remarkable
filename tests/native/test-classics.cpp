// Bounded, offline rule fixtures. Never opens a personal save or a network.
#include "../../src/paper-arcade/backend/Solitaire.h"
#include "../../src/paper-arcade/backend/Mahjong.h"
#include "../../src/paper-arcade/backend/Yahtzee.h"
#include <QCoreApplication>
#include <QJsonDocument>
#include <cassert>
#include <cstdio>

template<class G> static void roundTrip(const G &g){G restored;assert(restored.load(g.json()));assert(restored.json()==g.json());}
static QJsonObject position(QJsonObject v){v.remove("revision");return v;}
static Solitaire solitaire(int draw=1){Solitaire s;assert(s.command({{"op","solitaire_new"},{"seed",42},{"draw",draw}}).ok);return s;}
static Mahjong mahjong(quint32 seed=42){Mahjong m;assert(m.command({{"op","mahjong_new"},{"seed",double(seed)}}).ok);return m;}
static Yahtzee yahtzee(){Yahtzee y;assert(y.command({{"op","yahtzee_new"},{"seed",42}}).ok);return y;}
static void testSolitaire() {
    roundTrip(Solitaire());
    auto different=solitaire();assert(different.command({{"op","solitaire_new"},{"seed",43},{"draw",1}}).ok);assert(different.stock!=solitaire().stock);
    for(int draw:{1,3}) {
        auto s=solitaire(draw),same=solitaire(draw);assert(s.json()==same.json());assert(s.stock.size()==24);
        for(int i=0;i<7;i++)assert(s.tableau[i].size()==size_t(i+1)&&s.down[i]==i);
        auto initial=s.json();assert(s.command({{"op","solitaire_draw"}}).ok);assert(s.waste.size()==size_t(draw));roundTrip(s);
        assert(s.command({{"op","solitaire_undo"}}).ok);assert(position(s.json())==position(initial));
        auto stock=s.stock;while(!s.stock.empty())assert(s.command({{"op","solitaire_draw"}}).ok);
        assert(s.waste.size()==24);assert(s.command({{"op","solitaire_draw"}}).ok);assert(s.stock==stock&&s.waste.empty());roundTrip(s);
        assert(s.command({{"op","solitaire_restart"}}).ok);assert(position(s.json())==position(initial));
    }
    // Use a dedicated fully face-up, valid position for movement and flip rules.
    Solitaire s;s.started=true;s.tableau[0]={12,24,49};
    for(int c=0;c<52;c++)if(c!=12&&c!=24&&c!=49)s.stock.push_back(c);
    roundTrip(s);auto before=s.json();
    assert(!s.command({{"op","solitaire_move"},{"from","tableau"},{"pile",0},{"index",1},{"to","tableau"},{"target",1}}).ok);assert(s.json()==before);
    assert(s.command({{"op","solitaire_move"},{"from","tableau"},{"pile",0},{"index",0},{"to","tableau"},{"target",1}}).ok);assert(s.tableau[0].empty()&&s.tableau[1].size()==3);roundTrip(s);
    assert(s.command({{"op","solitaire_undo"}}).ok);assert(position(s.json())==position(before));
    s=Solitaire();s.started=true;s.tableau[1]={7,0};s.down[1]=1;
    for(int c=1;c<52;c++)if(c!=7)s.stock.push_back(c);
    before=s.json();assert(s.command({{"op","solitaire_move"},{"from","tableau"},{"pile",1},{"index",1},{"to","foundation"},{"target",0}}).ok);assert(s.down[1]==0);roundTrip(s);
    assert(s.command({{"op","solitaire_undo"}}).ok);assert(position(s.json())==position(before));
    s=Solitaire();s.started=true;s.draw=3;
    for(int suit=0;suit<4;suit++)for(int rank=0;rank<13;rank++)s.stock.push_back(suit*13+rank);
    s.waste.assign(s.stock.begin(),s.stock.end()-1);s.stock.erase(s.stock.begin(),s.stock.end()-1);roundTrip(s);
    assert(s.command({{"op","solitaire_draw"}}).ok);assert(s.waste.back()==51&&s.stock.empty());assert(s.command({{"op","solitaire_draw"}}).ok);assert(s.stock.front()==51&&s.stock.back()==0);roundTrip(s);
    s=Solitaire();s.started=true;
    for(int suit=0;suit<4;suit++){for(int rank=0;rank<12;rank++)s.foundations[suit].push_back(suit*13+rank);s.tableau[suit]={suit*13+12};}
    roundTrip(s);
    for(int suit=0;suit<4;suit++)assert(s.command({{"op","solitaire_move"},{"from","tableau"},{"pile",suit},{"index",0},{"to","foundation"},{"target",suit}}).ok);
    assert(s.won());roundTrip(s);assert(s.command({{"op","solitaire_undo"}}).ok&&!s.won());
    auto bad=s.json();bad["stock"]=QJsonArray{0};before=s.json();assert(!s.load(bad)&&s.json()==before);
    s=solitaire();for(int i=0;i<260;i++)assert(s.command({{"op","solitaire_draw"}}).ok);assert(s.history.size()==256&&!s.view().contains("history"));roundTrip(s);
}
static void testMahjong() {
    roundTrip(Mahjong());
    std::array<bool,144> gone{};assert(Mahjong::free(143,gone)&&!Mahjong::free(139,gone));assert(Mahjong::free(86,gone)&&!Mahjong::free(85,gone));gone[86]=true;assert(Mahjong::free(85,gone));
    assert(Mahjong::matches(34,37)&&Mahjong::matches(38,41)&&!Mahjong::matches(37,38)&&!Mahjong::matches(27,28));
    for(quint32 seed:{1u,7u,42u,4294967295u}) {
        auto m=mahjong(seed),same=mahjong(seed);assert(m.json()==same.json());auto initial=m.json();quint32 rng=seed;auto order=Mahjong::clearingOrder(rng);assert(order.size()==72);
        for(auto [a,b]:order){auto before=m.json();assert(m.command({{"op","mahjong_pair"},{"a",a},{"b",b}}).ok);assert(m.command({{"op","mahjong_undo"}}).ok);assert(position(m.json())==position(before));assert(m.command({{"op","mahjong_pair"},{"a",a},{"b",b}}).ok);}
        assert(m.view()["finished"].toBool());roundTrip(m);assert(m.command({{"op","mahjong_restart"}}).ok);assert(position(m.json())==position(initial));
        auto bad=m.json();bad["history"]=QJsonArray{QJsonArray{139,140}};assert(!m.load(bad));assert(position(m.json())==position(initial));
    }
    auto m=mahjong();auto before=m.json();assert(!m.command({{"op","mahjong_pair"},{"a",143},{"b",143}}).ok&&m.json()==before);
    // End-state without an available match, reached by valid alternative pairs.
    bool foundBlocked=false;
    for(int seed=1;seed<=8&&!foundBlocked;seed++) {
        m=mahjong(quint32(seed));
        for(int step=0;step<72&&!m.blocked();step++) {bool moved=false;for(int a=0;a<144&&!moved;a++)if(Mahjong::free(a,m.removed))for(int b=a+1;b<144;b++)if(Mahjong::free(b,m.removed)&&Mahjong::matches(m.faces[a],m.faces[b])){assert(m.command({{"op","mahjong_pair"},{"a",a},{"b",b}}).ok);moved=true;break;}if(!moved)break;}
        foundBlocked=m.blocked();if(foundBlocked){assert(m.view()["blocked"].toBool());roundTrip(m);assert(m.command({{"op","mahjong_undo"}}).ok);}
    }
    assert(foundBlocked);
}
static void testYahtzee() {
    roundTrip(Yahtzee());auto y=yahtzee(),same=yahtzee();assert(!y.command({{"op","yahtzee_score"},{"category",0}}).ok);
    assert(y.command({{"op","yahtzee_roll"}}).ok&&same.command({{"op","yahtzee_roll"}}).ok);assert(y.json()==same.json());auto dice=y.dice;
    auto different=yahtzee();assert(different.command({{"op","yahtzee_new"},{"seed",43}}).ok);assert(different.command({{"op","yahtzee_roll"}}).ok);assert(different.dice!=dice);
    assert(y.command({{"op","yahtzee_hold"},{"die",0}}).ok);roundTrip(y);assert(y.command({{"op","yahtzee_roll"}}).ok&&y.dice[0]==dice[0]);assert(y.command({{"op","yahtzee_roll"}}).ok);assert(!y.command({{"op","yahtzee_roll"}}).ok);
    y=yahtzee();y.rolls=1;
    struct Case{std::array<int,5> dice;int category,result;};
    for(auto test:std::vector<Case>{{{2,2,2,4,5},6,15},{{2,2,3,4,5},6,0},{{4,4,4,4,2},7,18},{{3,3,3,2,2},8,25},{{3,3,3,3,3},8,0},{{1,2,3,4,4},9,30},{{2,3,4,5,6},10,40},{{1,2,3,4,4},10,0},{{6,6,6,6,6},11,50},{{2,2,3,4,5},12,16}}){y.dice=test.dice;assert(y.score(test.category)==test.result);}
    y.dice={6,6,6,6,6};y.scores[11]=50;assert(y.permitted(5)&&!y.permitted(6));
    assert(y.command({{"op","yahtzee_score"},{"category",5}}).ok);assert(y.bonuses==1&&y.scores[5]==30);roundTrip(y);
    assert(y.command({{"op","yahtzee_undo"}}).ok);assert(y.bonuses==0&&y.scores[5]==-1&&y.rolls==1);roundTrip(y);
    y.scores[5]=30;assert(y.permitted(6)&&y.permitted(7)&&!y.permitted(8));y.scores[6]=30;y.scores[7]=30;
    assert(y.permitted(8)&&y.score(8)==25&&y.score(9)==30&&y.score(10)==40);
    y.scores[11]=0;assert(y.command({{"op","yahtzee_score"},{"category",8}}).ok&&y.bonuses==0);roundTrip(y);
    assert(y.command({{"op","yahtzee_roll"}}).ok);assert(!y.command({{"op","yahtzee_undo"}}).ok);
    y=yahtzee();
    for(int c=0;c<13;c++) {
        y.rolls=1;
        if(c<6)y.dice={c+1,c+1,c+1,c==0?2:1,c==0?2:1};
        else if(c==6)y.dice={5,5,5,2,3};else if(c==7)y.dice={4,4,4,4,2};else if(c==8)y.dice={3,3,3,2,2};else if(c==9)y.dice={1,2,3,4,4};else if(c==10)y.dice={2,3,4,5,6};else if(c==11)y.dice={6,6,6,6,6};else y.dice={2,2,3,4,5};
        assert(y.command({{"op","yahtzee_score"},{"category",c}}).ok);roundTrip(y);
    }
    assert(y.filled()==13&&y.upper()==63&&y.total()==297&&y.best==297);auto completed=y.json();assert(!y.command({{"op","yahtzee_roll"}}).ok);assert(y.json()==completed);
    assert(y.command({{"op","yahtzee_undo"}}).ok&&y.filled()==12&&y.best==0);roundTrip(y);
    auto bad=y.json();bad["rolls"]=4;auto before=y.json();assert(!y.load(bad)&&y.json()==before);
    y=yahtzee();y.rolls=1;y.dice={2,2,3,4,5};assert(y.command({{"op","yahtzee_score"},{"category",0}}).ok&&y.scores[0]==0&&y.filled()==1);roundTrip(y);
}
static void fixture() {
    auto s=solitaire();auto m=mahjong();auto y=yahtzee();assert(y.command({{"op","yahtzee_roll"}}).ok);y.command({{"op","yahtzee_hold"},{"die",0}});
    QJsonObject move;
    for(int attempt=0;attempt<25&&move.isEmpty();attempt++) {
        for(int from=0;from<7&&move.isEmpty();from++)for(int index=s.down[from];index<int(s.tableau[from].size())&&move.isEmpty();index++)for(int to=0;to<7;to++){
            QJsonObject c{{"op","solitaire_move"},{"from","tableau"},{"pile",from},{"index",index},{"to","tableau"},{"target",to}};auto copy=s;if(copy.command(c).ok){move=c;break;}
        }
        if(move.isEmpty())s.command({{"op","solitaire_draw"}});
    }
    assert(!move.isEmpty());quint32 rng=42;auto order=Mahjong::clearingOrder(rng);
    QJsonObject f{{"games",QJsonObject{{"solitaire",s.view()},{"mahjong",m.view()},{"yahtzee",y.view()}}},{"move",move},{"pair",QJsonArray{order[0].first,order[0].second}}};
    auto text=QJsonDocument(f).toJson(QJsonDocument::Compact);std::fwrite(text.constData(),1,size_t(text.size()),stdout);
}
int main(int argc,char **argv){QCoreApplication app(argc,argv);if(argc==2&&QString::fromLocal8Bit(argv[1])=="--fixture"){fixture();return 0;}testSolitaire();testMahjong();testYahtzee();puts("Classics: Klondike rules/undo, solvable Turtle deals/blocking, complete Yahtzee scoring/bonuses, and transactional save/resume passed.");}
