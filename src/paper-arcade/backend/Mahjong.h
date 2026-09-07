// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include "ClassicsCommon.h"

class Mahjong {
public:
    struct Position {int x,y,z;}; // Half-tile coordinates, for the staggered Turtle.
    bool started=false;
    quint32 seed=1,rng=1;
    int revision=0;
    std::array<int,144> faces{};
    std::array<bool,144> removed{};
    std::vector<std::pair<int,int>> history;
    static const std::array<Position,144> &layout();
    static bool free(int tile,const std::array<bool,144> &gone);
    static bool matches(int a,int b){return a==b||(a>=34&&a<38&&b>=34&&b<38)||(a>=38&&b>=38);}
    // Geometry-only construction witness, used by generation and rule tests.
    static std::vector<std::pair<int,int>> clearingOrder(quint32 &rng);
    bool blocked() const;
    GameResult command(const QJsonObject &v);
    QJsonObject json() const;
    QJsonObject view() const;
    bool load(const QJsonObject &v);
private:
    GameResult apply(QJsonObject v);
};
