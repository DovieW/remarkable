#pragma once
#include <QObject>
#include <QString>
#include <QTextBoundaryFinder>

// Qt's Unicode grapheme segmentation: no half-surrogates, combining marks,
// Indic conjuncts, flags, or joined emoji left behind by the soft keyboard.
class TextNavigation : public QObject {
    Q_OBJECT
public:
    using QObject::QObject;
    Q_INVOKABLE int boundary(const QString &text,int position,bool forward) const {
        QTextBoundaryFinder finder(QTextBoundaryFinder::Grapheme,text);
        finder.setPosition(qBound(0,position,int(text.size())));
        int target=forward?finder.toNextBoundary():finder.toPreviousBoundary();
        return target<0?(forward?int(text.size()):0):target;
    }
};
