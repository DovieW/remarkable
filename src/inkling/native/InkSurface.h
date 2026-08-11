#pragma once

#include <QPointF>
#include <QQuickItem>
#include <QString>
#include <QVariantList>
#include <QVariantMap>
#include <QVector>

class InkSurface : public QQuickItem {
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

signals:
    void strokesChanged();
    void toolChanged();
    void drawingChanged();
    void strokeStarted();
    void strokeFinished(const QVariantMap &stroke);

protected:
    QSGNode *updatePaintNode(QSGNode *oldNode, UpdatePaintNodeData *data) override;
    void geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry) override;
    void mousePressEvent(QMouseEvent *event) override;
    void mouseMoveEvent(QMouseEvent *event) override;
    void mouseReleaseEvent(QMouseEvent *event) override;
    void mouseUngrabEvent() override;

private:
    void appendPoint(const QPointF &position);
    void finishStroke();

    QVariantList m_strokes;
    QString m_tool = QStringLiteral("pen");
    QVector<QPointF> m_current;
    quint64 m_completedRevision = 1;
    bool m_drawing = false;
};
