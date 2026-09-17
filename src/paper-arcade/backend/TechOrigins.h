// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include "ClassicsCommon.h"

class TechOrigins {
public:
    int revision=0;
    QString active;
    QJsonObject progress;
    static const QJsonObject &catalog();
    static QJsonObject story(const QString &id);
    static QStringList storyIds();
    static bool ordered(const QJsonArray &ids);
    QJsonObject json() const;
    QJsonObject view() const;
    bool load(const QJsonObject &value);
    GameResult command(const QJsonObject &value);
private:
    GameResult apply(const QJsonObject &value);
};
