// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include <QJsonObject>

// Authored conversation scenes. AI interprets dialogue; the engine bounds state
// changes and chooses whether a proposed ending can actually be shown.
namespace OutwitStories {
constexpr int turnLimit=24;
bool contains(const QString &id);
QJsonObject create(const QString &id);
QString instructions(const QJsonObject &scene);
QJsonObject responseSchema();
bool validSave(const QJsonObject &scene);
bool advance(QJsonObject &scene,const QString &text,const QJsonObject &result);
}
