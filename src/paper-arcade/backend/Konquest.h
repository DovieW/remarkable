// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include <QJsonArray>
#include <QJsonObject>
#include <QString>
#include <vector>

class Konquest {
public:
    struct Planet {int x,y,owner,ships,production,kill;};
    struct Fleet {int from,to,owner,ships,arrival,kill;};
    std::vector<Planet> planets;
    std::vector<Fleet> fleets,orders;
    QStringList report;
    int turn=1,winner=-1;
    quint32 seed=1,rng=1;
    QString scenario="frontier",difficulty="standard";
    explicit Konquest(quint32 value=1){reset(value);}
    void reset(quint32 value,QString start="frontier",QString level="standard");
    static bool validOptions(const QString &start,const QString &level);
    int growth(const Planet &planet) const;
    int travel(int from,int to) const;
    int available(int from) const;
    bool queue(int from,int to,int ships);
    bool cancel(int index);
    bool endTurn();
    QJsonObject json() const;
    bool load(const QJsonObject &value);
private:
    quint32 random(quint32 bound);
    void bot(int owner);
    void launch(const Fleet &fleet);
    void arrival(const Fleet &fleet);
    void findWinner();
};
