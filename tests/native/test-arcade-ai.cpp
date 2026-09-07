#include "../../src/paper-arcade/backend/AiClient.h"
#include <QJsonArray>
#include <QJsonDocument>
#include <cassert>
int main() {
    QString error;
    assert(parseArcadeResponse("not json",error).isEmpty()&&!error.isEmpty());
    error.clear();assert(parseArcadeResponse("{\"status\":\"incomplete\"}",error).isEmpty()&&!error.isEmpty());
    auto body=[](QString type,QString text) {
        return QJsonDocument(QJsonObject{{"status","completed"},{"output",QJsonArray{QJsonObject{{"type","message"},
            {"content",QJsonArray{QJsonObject{{"type",type},{"text",text}}}}}}}}).toJson();
    };
    error.clear();assert(parseArcadeResponse(body("refusal","No"),error).isEmpty()&&!error.isEmpty());
    error.clear();assert(parseArcadeResponse(body("output_text","[]"),error).isEmpty()&&!error.isEmpty());
    error.clear();assert(parseArcadeResponse(body("output_text","{\"possible\":false}"),error).contains("possible")&&error.isEmpty());
}
