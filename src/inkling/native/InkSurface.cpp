#include "InkSurface.h"

#include <QColor>
#include <QMouseEvent>
#include <QPainter>
#include <QPen>
#include <QRect>
#include <QtMath>

namespace {
QVector<QPointF> pointsFromVariant(const QVariant &value) {
    QVector<QPointF> result;
    const QVariantList points = value.toList();
    result.reserve(points.size());
    for (const QVariant &entry : points) {
        const QVariantMap point = entry.toMap();
        bool xOk = false, yOk = false;
        const qreal x = point.value(QStringLiteral("x")).toDouble(&xOk);
        const qreal y = point.value(QStringLiteral("y")).toDouble(&yOk);
        if (xOk && yOk) result.append(QPointF(qBound(0.0, x, 1.0), qBound(0.0, y, 1.0)));
    }
    return result;
}

qreal strokeWidth(const QString &tool, qreal width, qreal height) {
    const qreal unit = qMax(0.72, qMin(width, height) / 1404.0);
    return (tool == QStringLiteral("eraser") ? 18.0 : 3.2) * unit;
}

void paintStroke(QPainter *painter, const QVector<QPointF> &normalized, const QString &tool,
                 qreal width, qreal height) {
    if (normalized.isEmpty() || width <= 0 || height <= 0) return;
    QPen pen(tool == QStringLiteral("eraser") ? QColor(QStringLiteral("#ffffff"))
                                               : QColor(QStringLiteral("#171713")));
    pen.setWidthF(strokeWidth(tool, width, height));
    pen.setCapStyle(Qt::RoundCap);
    pen.setJoinStyle(Qt::RoundJoin);
    painter->setPen(pen);
    QPointF previous(normalized.first().x() * width, normalized.first().y() * height);
    if (normalized.size() == 1) {
        painter->drawPoint(previous);
        return;
    }
    for (int index = 1; index < normalized.size(); ++index) {
        const QPointF next(normalized[index].x() * width, normalized[index].y() * height);
        painter->drawLine(previous, next);
        previous = next;
    }
}
}

InkSurface::InkSurface(QQuickItem *parent) : QQuickPaintedItem(parent) {
    setAcceptedMouseButtons(Qt::LeftButton);
    setAcceptTouchEvents(false);
    setAntialiasing(false);
    setOpaquePainting(false);
    setFillColor(Qt::transparent);
}

QVariantList InkSurface::strokes() const { return m_strokes; }

void InkSurface::setStrokes(const QVariantList &strokes) {
    bool appendOnly = strokes.size() >= m_strokes.size();
    for (int index = 0; appendOnly && index < m_strokes.size(); ++index)
        appendOnly = strokes[index] == m_strokes[index];
    if (!appendOnly) m_cacheInvalid = true;
    bool pendingCommitOnly = !m_pendingCommit.isEmpty() && strokes.size() == m_strokes.size() + 1 &&
                             strokes.last().toMap() == m_pendingCommit;
    for (int index = 0; pendingCommitOnly && index < m_strokes.size(); ++index)
        pendingCommitOnly = strokes[index] == m_strokes[index];
    m_strokes = strokes;
    m_commitAccepted = pendingCommitOnly;
    if (!pendingCommitOnly) update();
    emit strokesChanged();
}

QString InkSurface::tool() const { return m_tool; }

void InkSurface::setTool(const QString &tool) {
    const QString next = tool == QStringLiteral("eraser") ? QStringLiteral("eraser") : QStringLiteral("pen");
    if (m_tool == next) return;
    m_tool = next;
    emit toolChanged();
}

bool InkSurface::drawing() const { return m_drawing; }

void InkSurface::geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry) {
    QQuickPaintedItem::geometryChange(newGeometry, oldGeometry);
    if (newGeometry.size() != oldGeometry.size()) { m_cacheInvalid = true; update(); }
}

void InkSurface::paint(QPainter *painter) {
    painter->setRenderHint(QPainter::Antialiasing, false);
    const QSize pixels(qCeil(width()), qCeil(height()));
    if (pixels.isEmpty()) return;
    if (m_completed.size() != pixels || m_cacheInvalid) {
        m_completed = QImage(pixels, QImage::Format_ARGB32_Premultiplied);
        m_completed.fill(Qt::transparent);
        m_cachedStrokes = 0;
        m_cacheInvalid = false;
    }
    // Completed strokes are rasterized once. Dirty pen updates no longer unpack
    // every QVariant point and replay the entire page on each input event.
    QPainter cachePainter(&m_completed);
    cachePainter.setRenderHint(QPainter::Antialiasing, false);
    for (; m_cachedStrokes < m_strokes.size(); ++m_cachedStrokes) {
        const QVariant &entry = m_strokes[m_cachedStrokes];
        const QVariantMap stroke = entry.toMap();
        paintStroke(&cachePainter, pointsFromVariant(stroke.value(QStringLiteral("points"))),
                    stroke.value(QStringLiteral("tool")).toString(), width(), height());
    }
    cachePainter.end();
    painter->drawImage(QPointF(0, 0), m_completed);
    paintStroke(painter, m_current, m_tool, width(), height());
}

bool InkSurface::appendPoint(const QPointF &position) {
    if (width() <= 0 || height() <= 0 || m_current.size() >= 1000) return false;
    const QPointF normalized(qBound(0.0, position.x() / width(), 1.0),
                             qBound(0.0, position.y() / height(), 1.0));
    if (!m_current.isEmpty()) {
        const qreal dx = (normalized.x() - m_current.last().x()) * width();
        const qreal dy = (normalized.y() - m_current.last().y()) * height();
        if (dx * dx + dy * dy < 2.25) return false;
    }
    m_current.append(normalized);
    return true;
}

void InkSurface::updateSegment(const QPointF &first, const QPointF &second, const QString &tool) {
    const qreal margin = strokeWidth(tool, width(), height()) / 2.0 + 3.0;
    const QPointF a(first.x() * width(), first.y() * height());
    const QPointF b(second.x() * width(), second.y() * height());
    update(QRectF(a, b).normalized().adjusted(-margin, -margin, margin, margin).toAlignedRect());
}

void InkSurface::mousePressEvent(QMouseEvent *event) {
    if (event->source() != Qt::MouseEventNotSynthesized || event->button() != Qt::LeftButton) {
        event->ignore();
        return;
    }
    m_current.clear();
    m_drawing = true;
    if (appendPoint(event->position())) updateSegment(m_current.last(), m_current.last(), m_tool);
    event->accept();
    emit drawingChanged();
    emit strokeStarted();
}

void InkSurface::mouseMoveEvent(QMouseEvent *event) {
    if (!m_drawing) { event->ignore(); return; }
    const QPointF previous = m_current.isEmpty() ? QPointF() : m_current.last();
    if (appendPoint(event->position()))
        updateSegment(m_current.size() == 1 ? m_current.last() : previous, m_current.last(), m_tool);
    event->accept();
}

void InkSurface::mouseReleaseEvent(QMouseEvent *event) {
    if (!m_drawing) { event->ignore(); return; }
    const QPointF previous = m_current.isEmpty() ? QPointF() : m_current.last();
    if (appendPoint(event->position()))
        updateSegment(m_current.size() == 1 ? m_current.last() : previous, m_current.last(), m_tool);
    event->accept();
    finishStroke();
}

void InkSurface::mouseUngrabEvent() { finishStroke(); }

void InkSurface::finishStroke() {
    if (!m_drawing) return;
    QVariantList points;
    points.reserve(m_current.size());
    for (const QPointF &point : m_current) {
        QVariantMap entry;
        entry.insert(QStringLiteral("x"), point.x());
        entry.insert(QStringLiteral("y"), point.y());
        points.append(entry);
    }
    QVariantMap stroke;
    stroke.insert(QStringLiteral("tool"), m_tool);
    stroke.insert(QStringLiteral("points"), points);
    m_drawing = false;
    emit drawingChanged();
    m_pendingCommit = stroke;
    m_commitAccepted = false;
    if (!points.isEmpty()) emit strokeFinished(stroke);
    m_current.clear();
    if (!m_commitAccepted) update();
    m_pendingCommit.clear();
    m_commitAccepted = false;
}
