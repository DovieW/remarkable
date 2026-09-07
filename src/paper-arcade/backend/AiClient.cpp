// SPDX-License-Identifier: GPL-2.0-or-later
#include "AiClient.h"
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <curl/curl.h>
#include <sys/stat.h>
#include <unistd.h>

namespace {
size_t append(char *data,size_t size,size_t count,void *target) {
    auto out=static_cast<QByteArray *>(target);
    if(count&&size>1024*1024/count)return 0;
    size_t bytes=size*count;if(bytes>1024*1024||size_t(out->size())+bytes>1024*1024)return 0;
    out->append(data,int(bytes));return bytes;
}
int progress(void *data,curl_off_t,curl_off_t,curl_off_t,curl_off_t){return static_cast<std::atomic_bool *>(data)->load()?1:0;}
}
QJsonObject parseArcadeResponse(const QByteArray &body,QString &error) {
    QJsonParseError parse;auto document=QJsonDocument::fromJson(body,&parse);
    if(parse.error!=QJsonParseError::NoError||!document.isObject()){error="Invalid API response; no game changes.";return {};}
    auto response=document.object();
    if(response["status"]!="completed"){error="AI reply was incomplete; no turn consumed. Try again.";return {};}
    QByteArray text;
    for(auto item:response["output"].toArray()) {
        auto message=item.toObject();if(message["type"]!="message")continue;
        for(auto content:message["content"].toArray()) {
            auto piece=content.toObject();
            if(piece["type"]=="refusal"){error="AI declined this request; no turn consumed.";return {};}
            if(piece["type"]=="output_text")text+=piece["text"].toString().toUtf8();
        }
    }
    auto result=QJsonDocument::fromJson(text,&parse);
    if(parse.error!=QJsonParseError::NoError||!result.isObject()){error="AI did not return a valid game result; no turn consumed.";return {};}
    return result.object();
}
QJsonObject requestArcadeAi(const QJsonObject &request,std::atomic_bool &cancel,QString &error) {
    // The only shared resource is the owner-approved existing key. No Inkling
    // settings, canvas, conversations, identifiers or prompt are read here.
    constexpr const char *path="/home/root/.config/inkling/openai-api-key";
    struct stat info;
    if(lstat(path,&info)||!S_ISREG(info.st_mode)||info.st_uid!=geteuid()||(info.st_mode&077)||info.st_size<20||info.st_size>512) {
        error="The existing Inkling key is unavailable or has unsafe permissions. Offline games still work.";return {};
    }
    QFile keyFile(path);if(!keyFile.open(QIODevice::ReadOnly)){error="Could not read the existing key.";return {};}
    QByteArray key=keyFile.read(513).trimmed();keyFile.close();
    if(key.contains('\n')||key.contains('\r')||key.size()<20){error="Invalid key file format.";key.fill(0);return {};}
    QByteArray authorization="Authorization: Bearer "+key;key.fill(0);
    CURL *curl=curl_easy_init();if(!curl){authorization.fill(0);error="Could not initialize HTTPS.";return {};}
    curl_slist *headers=nullptr;
    headers=curl_slist_append(headers,authorization.constData());authorization.fill(0);
    headers=curl_slist_append(headers,"Content-Type: application/json");
    QByteArray payload=QJsonDocument(request).toJson(QJsonDocument::Compact),body;
    curl_easy_setopt(curl,CURLOPT_URL,"https://api.openai.com/v1/responses");
    curl_easy_setopt(curl,CURLOPT_POST,1L);
    curl_easy_setopt(curl,CURLOPT_POSTFIELDS,payload.constData());
    curl_easy_setopt(curl,CURLOPT_POSTFIELDSIZE,long(payload.size()));
    curl_easy_setopt(curl,CURLOPT_HTTPHEADER,headers);
    curl_easy_setopt(curl,CURLOPT_PROTOCOLS_STR,"https");
    curl_easy_setopt(curl,CURLOPT_FOLLOWLOCATION,0L);
    curl_easy_setopt(curl,CURLOPT_PROXY,""); // No ambient proxy can redirect the shared credential.
    curl_easy_setopt(curl,CURLOPT_SSL_VERIFYPEER,1L);
    curl_easy_setopt(curl,CURLOPT_SSL_VERIFYHOST,2L);
    curl_easy_setopt(curl,CURLOPT_NOSIGNAL,1L);
    curl_easy_setopt(curl,CURLOPT_CONNECTTIMEOUT,10L);
    curl_easy_setopt(curl,CURLOPT_TIMEOUT,45L);
    curl_easy_setopt(curl,CURLOPT_WRITEFUNCTION,append);
    curl_easy_setopt(curl,CURLOPT_WRITEDATA,&body);
    curl_easy_setopt(curl,CURLOPT_NOPROGRESS,0L);
    curl_easy_setopt(curl,CURLOPT_XFERINFOFUNCTION,progress);
    curl_easy_setopt(curl,CURLOPT_XFERINFODATA,&cancel);
    auto result=curl_easy_perform(curl);long status=0;curl_easy_getinfo(curl,CURLINFO_RESPONSE_CODE,&status);
    // Do not print HTTP bodies, headers, provider IDs, or credentials.
    curl_slist_free_all(headers);curl_easy_cleanup(curl);
    if(cancel.load()){error="Cancelled. No turn consumed; a submitted API request may still be billed.";return {};}
    if(result!=CURLE_OK){error="AI connection failed or timed out. Your game is saved; retry when online.";return {};}
    if(status<200||status>=300){error=QString("AI request failed (HTTP %1). No turn consumed; no automatic retry or tier change.").arg(status);return {};}
    return parseArcadeResponse(body,error);
}
