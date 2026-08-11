#include "InkSurface.h"

#include <QColor>
#include <QMouseEvent>
#include <QSGFlatColorMaterial>
#include <QSGGeometry>
#include <QSGGeometryNode>
#include <QSGNode>
#include <QSizeF>
#include <QtMath>

namespace {
class InkRootNode final : public QSGNode {
public:
    quint64 completedRevision = 0;
    QVariantList completedStrokes;
    QSizeF renderedSize;
    QSGGeometryNode *currentNode = nullptr;
};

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

QSGGeometryNode *strokeNode(const QVector<QPointF> &normalized, const QString &tool,
                            qreal width, qreal height) {
    if (normalized.isEmpty() || width <= 0 || height <= 0) return nullptr;
    const qreal unit = qMax(0.72, qMin(width, height) / 1404.0);
    const qreal halfWidth = (tool == QStringLiteral("eraser") ? 18.0 : 3.2) * unit / 2.0;
    const int pointCount = normalized.size() == 1 ? 2 : normalized.size();
    auto *geometry = new QSGGeometry(QSGGeometry::defaultAttributes_Point2D(), pointCount * 2);
    geometry->setDrawingMode(QSGGeometry::DrawTriangleStrip);
    QSGGeometry::Point2D *vertices = geometry->vertexDataAsPoint2D();

    for (int index = 0; index < pointCount; ++index) {
        const int sourceIndex = normalized.size() == 1 ? 0 : index;
        QPointF center(normalized[sourceIndex].x() * width, normalized[sourceIndex].y() * height);
        QPointF direction;
        if (normalized.size() == 1) {
            direction = QPointF(1.0, 0.0);
            center.rx() += index == 0 ? -halfWidth : halfWidth;
        } else if (index == 0) {
            direction = QPointF((normalized[1].x() - normalized[0].x()) * width,
                                (normalized[1].y() - normalized[0].y()) * height);
        } else if (index == normalized.size() - 1) {
            direction = QPointF((normalized[index].x() - normalized[index - 1].x()) * width,
                                (normalized[index].y() - normalized[index - 1].y()) * height);
        } else {
            direction = QPointF((normalized[index + 1].x() - normalized[index - 1].x()) * width,
                                (normalized[index + 1].y() - normalized[index - 1].y()) * height);
        }
        const qreal length = qSqrt(direction.x() * direction.x() + direction.y() * direction.y());
        const QPointF normal = length > 0.0001
            ? QPointF(-direction.y() * halfWidth / length, direction.x() * halfWidth / length)
            : QPointF(0.0, halfWidth);
        vertices[index * 2].set(center.x() + normal.x(), center.y() + normal.y());
        vertices[index * 2 + 1].set(center.x() - normal.x(), center.y() - normal.y());
    }

    auto *material = new QSGFlatColorMaterial;
    material->setColor(tool == QStringLiteral("eraser") ? QColor(QStringLiteral("#ffffff"))
                                                         : QColor(QStringLiteral("#171713")));
    auto *node = new QSGGeometryNode;
    node->setGeometry(geometry);
    node->setFlag(QSGNode::OwnsGeometry);
    node->setMaterial(material);
    node->setFlag(QSGNode::OwnsMaterial);
    return node;
}

void clearChildren(InkRootNode *root) {
    while (QSGNode *child = root->firstChild()) {
        root->removeChildNode(child);
        delete child;
    }
    root->currentNode = nullptr;
}
}

InkSurface::InkSurface(QQuickItem *parent) : QQuickItem(parent) {
    setFlag(ItemHasContents, true);
    setAcceptedMouseButtons(Qt::LeftButton);
    setAcceptTouchEvents(false);
}

QVariantList InkSurface::strokes() const { return m_strokes; }

void InkSurface::setStrokes(const QVariantList &strokes) {
    m_strokes = strokes;
    ++m_completedRevision;
    update();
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
    QQuickItem::geometryChange(newGeometry, oldGeometry);
    if (newGeometry.size() != oldGeometry.size()) {
        ++m_completedRevision;
        update();
    }
}

QSGNode *InkSurface::updatePaintNode(QSGNode *oldNode, UpdatePaintNodeData *) {
    auto *root = static_cast<InkRootNode *>(oldNode);
    if (!root) root = new InkRootNode;
    if (root->completedRevision != m_completedRevision) {
        bool appendOnly = root->renderedSize == QSizeF(width(), height()) &&
                          root->completedStrokes.size() <= m_strokes.size();
        for (int index = 0; appendOnly && index < root->completedStrokes.size(); ++index)
            appendOnly = root->completedStrokes[index] == m_strokes[index];
        int firstNewStroke = root->completedStrokes.size();
        if (!appendOnly) {
            clearChildren(root);
            firstNewStroke = 0;
        }
        for (int index = firstNewStroke; index < m_strokes.size(); ++index) {
            const QVariant &entry = m_strokes[index];
            const QVariantMap stroke = entry.toMap();
            if (QSGGeometryNode *node = strokeNode(pointsFromVariant(stroke.value(QStringLiteral("points"))),
                                                   stroke.value(QStringLiteral("tool")).toString(), width(), height()))
                root->appendChildNode(node);
        }
        root->completedStrokes = m_strokes;
        root->renderedSize = QSizeF(width(), height());
        root->completedRevision = m_completedRevision;
    }
    if (root->currentNode) {
        root->removeChildNode(root->currentNode);
        delete root->currentNode;
        root->currentNode = nullptr;
    }
    if (!m_current.isEmpty()) {
        root->currentNode = strokeNode(m_current, m_tool, width(), height());
        if (root->currentNode) root->appendChildNode(root->currentNode);
    }
    return root;
}

void InkSurface::appendPoint(const QPointF &position) {
    if (width() <= 0 || height() <= 0 || m_current.size() >= 1000) return;
    const QPointF normalized(qBound(0.0, position.x() / width(), 1.0),
                             qBound(0.0, position.y() / height(), 1.0));
    if (!m_current.isEmpty()) {
        const qreal dx = (normalized.x() - m_current.last().x()) * width();
        const qreal dy = (normalized.y() - m_current.last().y()) * height();
        if (dx * dx + dy * dy < 2.25) return;
    }
    m_current.append(normalized);
    update();
}

void InkSurface::mousePressEvent(QMouseEvent *event) {
    if (event->source() != Qt::MouseEventNotSynthesized || event->button() != Qt::LeftButton) {
        event->ignore();
        return;
    }
    m_current.clear();
    m_drawing = true;
    appendPoint(event->position());
    event->accept();
    emit drawingChanged();
    emit strokeStarted();
}

void InkSurface::mouseMoveEvent(QMouseEvent *event) {
    if (!m_drawing) { event->ignore(); return; }
    appendPoint(event->position());
    event->accept();
}

void InkSurface::mouseReleaseEvent(QMouseEvent *event) {
    if (!m_drawing) { event->ignore(); return; }
    appendPoint(event->position());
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
    if (!points.isEmpty()) emit strokeFinished(stroke);
    m_current.clear();
    update();
}
