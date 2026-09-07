// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include "ClassicsCommon.h"

class Solitaire {
public:
    bool started=false;
    quint32 seed=1,rng=1;
    int revision=0,draw=1,moves=0;
    std::array<std::vector<int>,7> tableau;
    std::array<int,7> down{};
    std::array<std::vector<int>,4> foundations;
    std::vector<int> stock,waste;
    QJsonArray history;
    static int rank(int card){return card%13+1;}
    static int suit(int card){return card/13;}
    static bool red(int card){return suit(card)==1||suit(card)==2;}
    static bool follows(int upper,int lower){return rank(upper)==rank(lower)+1&&red(upper)!=red(lower);}
    bool won() const;
    GameResult command(const QJsonObject &v);
    QJsonObject json(bool includeHistory=true) const;
    QJsonObject view() const;
    bool load(const QJsonObject &v,bool includeHistory=true);
private:
    GameResult apply(QJsonObject v);
    void remember();
};
