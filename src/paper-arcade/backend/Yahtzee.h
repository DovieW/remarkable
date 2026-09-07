// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include "ClassicsCommon.h"

class Yahtzee {
public:
    bool started=false;
    quint32 seed=1,rng=1;
    int revision=0,rolls=0,bonuses=0,best=0;
    std::array<int,5> dice{};
    std::array<bool,5> held{};
    std::array<int,13> scores{{-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1}};
    QJsonObject undo;
    int filled() const;
    int upper() const;
    int total() const;
    bool five() const;
    bool permitted(int category) const;
    int score(int category) const;
    GameResult command(const QJsonObject &v);
    QJsonObject json(bool includeUndo=true) const;
    QJsonObject view() const;
    bool load(const QJsonObject &v,bool includeUndo=true);
private:
    GameResult apply(const QJsonObject &v);
};
