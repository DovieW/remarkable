// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include "Konquest.h"
#include "Hollowkeep.h"
#include "Ironbound.h"
#include "Hearthlands.h"
#include "Solitaire.h"
#include "Mahjong.h"
#include "Yahtzee.h"
#include <QJsonDocument>

class ArcadeEngine {
public:
    Konquest conquest;
    Hollowkeep hollowkeep;
    Ironbound ironbound;
    Hearthlands hearthlands;
    Solitaire solitaire;
    Mahjong mahjong;
    Yahtzee yahtzee;
    QJsonObject alchemy,scenarios,settings,drafts;
    QString scenario="merchant";
    ArcadeEngine();
    QJsonObject snapshot() const;
    QJsonObject display() const;
    static bool offlineOp(const QString &op);
    GameResult offlineCommand(const QJsonObject &value);
    bool load(const QJsonObject &value);
    QString command(const QJsonObject &value);
    QJsonObject request(const QJsonObject &value,QString &error) const;
    QString complete(const QJsonObject &command,const QJsonObject &result);
    static QString pair(const QString &a,const QString &b);
    static QJsonObject recipes();
    static QJsonObject newScenario(const QString &id);
private:
    QString combine(const QString &a,const QString &b,const QString &result,const QString &source);
};
