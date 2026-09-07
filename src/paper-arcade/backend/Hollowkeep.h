// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include "GameCommon.h"
#include <array>

class Hollowkeep {
public:
    struct Card {const char *name,*effect;int cost,power,range;};
    struct Enemy {int pos=0,hp=1,type=0,burn=0,stun=0;bool active=false,elite=false;std::vector<int> intent;};
    static const std::array<Card,24> cards;
    static const QStringList relicNames,relicDescriptions;
    QString phase="idle",difficulty="standard",starter="vanguard";
    quint32 seed=1,rng=1;
    int revision=0,floor=1,pos=64,hp=30,maxHp=30,energy=3,movement=2,block=0,round=1,gold=25,score=0,best=0;
    bool key=false;
    std::array<int,81> board{},seen{},objects{};
    std::vector<int> deck,drawPile,hand,discard,exhaust,relics,rewards,shop;
    int shopRelic=-1;
    std::vector<Enemy> enemies;
    QStringList report;
    GameResult command(const QJsonObject &v);
    QJsonObject json() const;
    QJsonObject view() const;
    bool load(const QJsonObject &v);
    std::vector<int> moves() const;
    std::vector<int> targets(int slot) const;
    QJsonObject cardInfo(int code) const;
private:
    GameResult apply(const QJsonObject &v);
    int enemyAt(int cell) const;
    bool sight(int a,int b) const;
    bool relic(int id) const;
    int power(int code) const;
    std::vector<int> path(int target,int limit) const;
    void generateFloor();
    void reveal();
    void beginBattle();
    void draw(int count);
    void telegraph();
    void finishEnemies();
    void hurtEnemy(int index,int amount,bool piercing=false);
    void pushEnemy(int index);
    void acquireRelic(int id);
    void chooseRewards();
};
