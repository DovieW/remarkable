// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include "GameCommon.h"
#include <array>

namespace ClassicsCommon {
// Separate from the existing games: their saved random sequences must not change.
inline quint32 random(quint32 &state,quint32 bound) {
    const quint32 limit=UINT32_MAX-(UINT32_MAX%bound);
    quint32 value;
    do {GameCommon::random(state,0);value=state;} while(value>limit);
    return (value-1)%bound; // xorshift's nonzero state space is 1..UINT32_MAX.
}
template<class T> void shuffle(T &items,quint32 &rng) {
    for(size_t i=items.size();i>1;--i)std::swap(items[i-1],items[random(rng,quint32(i))]);
}
inline bool metadata(const QJsonObject &v) {
    return v["started"].isBool()&&GameCommon::seedValid(v["seed"])&&GameCommon::seedValid(v["rng"])&&
        GameCommon::integer(v["revision"],0,1000000000);
}
}
