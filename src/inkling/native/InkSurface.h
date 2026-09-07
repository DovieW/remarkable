#pragma once

#include <QPointF>
#include <QImage>
#include <QQuickPaintedItem>
#include <QString>
#include <QVariantList>
#include <QVariantMap>
#include <QVector>

class QPainter;

class InkSurface : public QQuickPaintedItem {
    Q_OBJECT
    Q_PROPERTY(QVariantList strokes READ strokes WRITE setStrokes NOTIFY strokesChanged)
    Q_PROPERTY(QString tool READ tool WRITE setTool NOTIFY toolChanged)
    Q_PROPERTY(bool drawing READ drawing NOTIFY drawingChanged)

public:
    explicit InkSurface(QQuickItem *parent = nullptr);

    QVariantList strokes() const;
    void setStrokes(const QVariantList &strokes);
    QString tool() const;
    void setTool(const QString &tool);
    bool drawing() const;
    void paint(QPainter *painter) override;

signals:
    void strokesChanged();
    void toolChanged();
    void drawingChanged();
    void strokeStarted();
    void strokeFinished(const QVariantMap &stroke);

protected:
    void geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry) override;
    void mousePressEvent(QMouseEvent *event) override;
    void mouseMoveEvent(QMouseEvent *event) override;
    void mouseReleaseEvent(QMouseEvent *event) override;
    void mouseUngrabEvent() override;

private:
    bool appendPoint(const QPointF &position);
    void updateSegment(const QPointF &first, const QPointF &second, const QString &tool);
    void finishStroke();

    QVariantList m_strokes;
    QString m_tool = QStringLiteral("pen");
    QVector<QPointF> m_current;
    QVariantMap m_pendingCommit;
    bool m_commitAccepted = false;
    bool m_drawing = false;
    QImage m_completed;
    int m_cachedStrokes = 0;
    bool m_cacheInvalid = true;
};
