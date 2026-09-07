// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include "GameCommon.h"
#include <array>

class Ironbound {
public:
    struct Mech {int pos=0,hp=4,maxHp=4,power=0,range=0;bool moved=false,acted=false;};
    struct Enemy {int pos=0,hp=3,type=0,direction=6;};
    QString phase="idle",difficulty="standard";
    quint32 seed=1,rng=1;
    int revision=0,mission=1,turn=1,city=6,score=0,best=0,layout=0;
    std::array<int,36> board{};
    std::array<Mech,3> mechs{};
    std::vector<Enemy> enemies,incoming;
    QJsonArray undo;
    QStringList report;
    GameResult command(const QJsonObject &v);
    QJsonObject json(bool includeUndo=true) const;
    QJsonObject view() const;
    bool load(const QJsonObject &v,bool allowUndo=true);
    std::vector<int> moves(int unit) const;
    std::vector<int> targets(int unit) const;
    std::vector<int> attack(const Enemy &enemy) const;
private:
    GameResult apply(const QJsonObject &v);
    int enemyAt(int pos) const;
    int mechAt(int pos) const;
    bool occupied(int pos) const;
    void battlefield();
    void telegraph();
    void damage(int pos,int amount);
    void push(int pos,int delta);
    void clean();
    void remember();
};
