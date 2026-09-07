// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include "GameCommon.h"
#include <array>

class Hearthlands {
public:
    struct Tile {int pattern=-1,rotation=0;};
    struct Goal {int terrain=0,target=4;};
    bool started=false;
    quint32 seed=1,rng=1;
    int revision=0,placed=0,score=0,best=0,completed=0;
    std::array<Tile,91> board{};
    std::array<int,3> offer{0,1,2};
    std::array<Goal,3> goals{{{0,4},{1,4},{3,4}}};
    QJsonObject undo;
    static std::pair<int,int> coordinate(int index);
    static int index(int q,int r);
    static int neighbor(int index,int side);
    static int edge(int pattern,int rotation,int side);
    bool legal(int cell) const;
    std::array<int,4> regions() const;
    QJsonObject preview(int cell,int slot,int rotation) const;
    GameResult command(const QJsonObject &v);
    QJsonObject json(bool includeUndo=true) const;
    QJsonObject view() const;
    bool load(const QJsonObject &v,bool allowUndo=true);
private:
    GameResult apply(const QJsonObject &v);
};
