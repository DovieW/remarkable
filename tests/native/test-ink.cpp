#include "../../src/inkling/native/InkSurface.cpp"
#include <QGuiApplication>
#include <QElapsedTimer>
#include <QImage>
#include <cassert>
#include <cstdio>

int main(int argc,char **argv) {
    QGuiApplication app(argc,argv);
    InkSurface surface;surface.setWidth(1100);surface.setHeight(1100);
    QVariantList strokes;
    for(int i=0;i<256;i++) {
        QVariantList points;
        for(int j=0;j<150;j++)points.append(QVariantMap{{"x",(j*5+i*11)%1000/1000.0},{"y",(i*9+j*2)%1000/1000.0}});
        strokes.append(QVariantMap{{"tool",i%10==0?"eraser":"pen"},{"points",points}});
    }
    surface.setStrokes(strokes);
    QImage actual(1100,1100,QImage::Format_ARGB32_Premultiplied),expected=actual;
    actual.fill(Qt::transparent);expected.fill(Qt::transparent);
    {QPainter p(&actual);surface.paint(&p);}
    {QPainter p(&expected);for(const auto &entry:strokes){auto s=entry.toMap();paintStroke(&p,pointsFromVariant(s["points"]),s["tool"].toString(),1100,1100);}}
    assert(actual==expected);
    QElapsedTimer timer;timer.start();
    for(int i=0;i<30;i++){QPainter p(&actual);p.setClipRect(100,100,30,30);surface.paint(&p);}
    std::printf("Full page: 256 strokes / 38400 points, average dirty paint %.3f ms\n",timer.nsecsElapsed()/30000000.0);
    strokes.removeLast();surface.setStrokes(strokes);actual.fill(Qt::transparent);expected.fill(Qt::transparent);
    {QPainter p(&actual);surface.paint(&p);}
    {QPainter p(&expected);for(const auto &entry:strokes){auto s=entry.toMap();paintStroke(&p,pointsFromVariant(s["points"]),s["tool"].toString(),1100,1100);}}
    assert(actual==expected);
    surface.setStrokes({});actual.fill(Qt::transparent);{QPainter p(&actual);surface.paint(&p);}
    QImage empty=actual;empty.fill(Qt::transparent);assert(actual==empty);
    puts("Ink cache matches reference pixels, including eraser, undo, and clear.");
}
