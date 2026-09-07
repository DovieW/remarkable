#include "../../src/shared/native/TextNavigation.h"
#include <QCoreApplication>
#include <cassert>
int main(int argc,char **argv) {
    QCoreApplication app(argc,argv);
    TextNavigation navigation;
    for(const char *value:{"e\u0301","\U0001F1FA\U0001F1F8","\U0001F468\u200D\U0001F469\u200D\U0001F467"}) {
        QString text=QString::fromUtf8(value);
        assert(navigation.boundary(text,0,true)==text.size());
        assert(navigation.boundary(text,text.size(),false)==0);
    }
    assert(navigation.boundary("abc",0,false)==0);
    assert(navigation.boundary("abc",3,true)==3);
}
