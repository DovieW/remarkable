// Test-only AI worker: no credentials, curl requests or other network access.
#include "../../src/paper-arcade/backend/AiClient.h"
#include <QJsonArray>
#include <QJsonDocument>
#include <thread>
#include <chrono>
QJsonObject requestArcadeAi(const QJsonObject &request,std::atomic_bool &cancel,QString &error) {
    for(int i=0;i<50&&!cancel.load();i++)std::this_thread::sleep_for(std::chrono::milliseconds(10));
    if(cancel.load()){error="Synthetic cancellation.";return {};}
    auto text=request["input"].toArray().last().toObject()["content"].toString();
    if(text=="[fail]"){error="Synthetic transport failure.";return {};}
    auto schema=request["text"].toObject()["format"].toObject()["schema"].toObject();
    if(schema["properties"].toObject().contains("possible")) {
        auto ingredients=QJsonDocument::fromJson(text.toUtf8()).object()["ingredients"].toArray();
        if(ingredients.first().toObject()["name"]=="Earth")return {{"possible",false},{"name",""},{"description",""},{"icon","star"},{"reason","No useful connection in this test."}};
        return {{"possible",true},{"name","Echo"},{"description","A sound bouncing back."},{"icon","music"},{"reason","Air repeats itself."}};
    }
    if(schema["properties"].toObject().contains("movement"))
        return {{"reply","Synthetic conversational reply."},{"closing",""},{"movement",0},{"decision","continue"}};
    return {{"reply","Synthetic reply."},{"action","inspect"},{"target","voucher"},{"offer",0},{"evidence",QJsonArray()}};
}
