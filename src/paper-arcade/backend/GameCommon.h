// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include <QJsonArray>
#include <QJsonObject>
#include <QStringList>
#include <algorithm>
#include <cmath>
#include <vector>
#include <tuple>

struct GameResult {
    bool ok=false;
    QString message;
    bool refresh=false;
};
namespace GameCommon {
inline bool integer(const QJsonValue &v,double lo,double hi) {
    return v.isDouble()&&std::isfinite(v.toDouble())&&std::floor(v.toDouble())==v.toDouble()&&v.toDouble()>=lo&&v.toDouble()<=hi;
}
inline quint32 random(quint32 &state,quint32 bound) {
    state^=state<<13;state^=state>>17;state^=state<<5;
    return bound?state%bound:0;
}
inline bool seedValid(const QJsonValue &v){return integer(v,1,4294967295.0);}
inline bool levelValid(const QString &s){return s=="standard"||s=="relaxed";}
inline QJsonArray array(const std::vector<int> &v){QJsonArray a;for(int x:v)a.append(x);return a;}
inline bool ints(const QJsonValue &v,std::vector<int> &out,int lo,int hi,int min,int max) {
    if(!v.isArray()||v.toArray().size()<min||v.toArray().size()>max)return false;
    out.clear();for(const auto &x:v.toArray()){if(!integer(x,lo,hi))return false;out.push_back(x.toInt());}return true;
}
inline int distance(int a,int b,int width){return std::abs(a%width-b%width)+std::abs(a/width-b/width);}
inline std::vector<int> adjacent(int p,int width) {
    std::vector<int> out;for(int q:{p-width,p+1,p+width,p-1})if(q>=0&&q<width*width&&distance(p,q,width)==1)out.push_back(q);return out;
}
inline bool cardinal(int a,int b,int width){return a!=b&&(a/width==b/width||a%width==b%width);}
inline int step(int a,int b,int width){return a/width==b/width?(b>a?1:-1):(b>a?width:-width);}
inline int shifted(int p,int delta,int width){int q=p+delta;return q>=0&&q<width*width&&distance(p,q,width)==1?q:-1;}
}
