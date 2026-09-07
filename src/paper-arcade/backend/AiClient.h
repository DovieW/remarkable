// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include <QJsonObject>
#include <QByteArray>
#include <QString>
#include <atomic>
QJsonObject parseArcadeResponse(const QByteArray &body,QString &error);
QJsonObject requestArcadeAi(const QJsonObject &request,std::atomic_bool &cancel,QString &error);
