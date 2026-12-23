//! Asks YouTube Music for pages, songs and searches, the same way its website does.

use crate::models::{Item, Lyrics, Page, Queue};
use crate::parser::{self, Look};
use crate::player_page::{self, SITE};
use serde_json::{json, Value};
use sha1::{Digest, Sha1};
use std::time::{SystemTime, UNIX_EPOCH};
use tauri::AppHandle;

type Result<T> = std::result::Result<T, String>;

/// Everything needed to talk to YouTube Music.
pub struct YouTube {
    pub http: reqwest::Client,
}

impl YouTube {
    /// Sends one request. All the functions below go through here.
    async fn ask(&self, app: &AppHandle, what: &str, mut body: Value) -> Result<Value> {
        let client = player_page::client(app).await
            .ok_or("YouTube Music didn't load. Check your internet connection.")?;
        body["context"] = json!({
            "client": {
                "clientName": "WEB_REMIX",
                "clientVersion": client.version,
                "hl": client.language.as_deref().unwrap_or("en"),
                "gl": client.country.as_deref().unwrap_or("US"),
                "visitorData": client.visitor.as_deref().unwrap_or(""),
            },
            "user": match &client.page_id {
                Some(id) => json!({ "onBehalfOfUser": id }),
                None => json!({}),
            },
        });

        let mut request = self.http.post(format!("{SITE}/youtubei/v1/{what}?prettyPrint=false"))
            .header("Origin", SITE)
            .header("X-Origin", SITE)
            .header("Referer", format!("{SITE}/"))
            .header("User-Agent", client.user_agent)
            .header("X-Youtube-Client-Name", "67")
            .header("X-Youtube-Client-Version", client.version)
            .header("X-Goog-AuthUser", "0")
            .json(&body);
        if let Some(visitor) = client.visitor {
            request = request.header("X-Goog-Visitor-Id", visitor);
        }
        if let Some(id) = client.page_id {
            request = request.header("X-Goog-PageId", id);
        }
        let cookies = player_page::cookies(app);
        if let Some((_, secret)) = cookies.iter().find(|(name, _)| name == "SAPISID" || name == "__Secure-3PAPISID") {
            request = request.header("Authorization", signature(secret));
        }
        let cookies: Vec<String> = cookies.iter().map(|(name, value)| format!("{name}={value}")).collect();
        request = request.header("Cookie", cookies.join("; "));

        let reply = request.send().await.map_err(|_| "Couldn't reach YouTube Music. Check your internet connection.")?;
        let status = reply.status();
        if !status.is_success() {
            return Err(format!("YouTube Music returned an error ({}).", status.as_u16()));
        }
        reply.json().await.map_err(|_| "Couldn't read YouTube Music's reply.".to_owned())
    }

    pub async fn page(&self, app: &AppHandle, id: &str, params: Option<String>) -> Result<Page> {
        // An artist from your library: the plain artist page follows the prefix.
        let id = id.strip_prefix("MPLA").unwrap_or(id);
        let reply = self.ask(app, "browse", json!({ "browseId": id, "params": params })).await?;
        Ok(if ["VL", "MPRE", "MPSP"].iter().any(|start| id.starts_with(start)) {
            parser::collection(&reply, id)
        } else if id.starts_with("UC") {
            parser::artist(&reply)
        } else {
            parser::browse(&reply)
        })
    }

    pub async fn more(&self, app: &AppHandle, token: &str) -> Result<Page> {
        Ok(parser::more(&self.ask(app, "browse", json!({ "continuation": token })).await?))
    }

    /// The rest of a long playlist. If a part fails to load, returns the ones before it.
    pub async fn all_tracks(&self, app: &AppHandle, token: String) -> Vec<Item> {
        let mut tracks = vec![];
        let mut next = Some(token);
        for _ in 0..60 {
            let Some(token) = next else { break };
            let Ok(page) = self.more(app, &token).await else { break };
            if page.tracks.is_empty() {
                break;
            }
            tracks.extend(page.tracks.into_iter().filter(|t| t.video_id.is_some()));
            next = page.more.filter(|more| *more != token);
        }
        tracks
    }

    pub async fn search(&self, app: &AppHandle, query: &str) -> Result<Page> {
        Ok(parser::search(&self.ask(app, "search", json!({ "query": query })).await?))
    }

    pub async fn suggestions(&self, app: &AppHandle, text: &str) -> Result<Vec<String>> {
        Ok(parser::suggestions(&self.ask(app, "music/get_search_suggestions", json!({ "input": text })).await?))
    }

    pub async fn queue(&self, app: &AppHandle, video: Option<String>, playlist: Option<String>) -> Result<Queue> {
        let body = json!({
            "videoId": video,
            "playlistId": playlist,
            "enablePersistentPlaylistPanel": true,
            "isAudioOnly": true,
            "tunerSettingValue": "AUTOMIX_SETTING_NORMAL",
        });
        Ok(parser::queue(&self.ask(app, "next", body).await?))
    }

    pub async fn queue_more(&self, app: &AppHandle, token: &str, playlist: Option<String>) -> Result<Queue> {
        let body = json!({
            "continuation": token,
            "playlistId": playlist,
            "enablePersistentPlaylistPanel": true,
            "isAudioOnly": true,
        });
        Ok(parser::queue(&self.ask(app, "next", body).await?))
    }

    /// The untimed lyrics YouTube Music itself has.
    pub async fn plain_lyrics(&self, app: &AppHandle, id: &str) -> Option<Lyrics> {
        let reply = self.ask(app, "browse", json!({ "browseId": id })).await.ok()?;
        let shelf = reply.find("musicDescriptionShelfRenderer");
        Some(Lyrics {
            text: Some(shelf.text("description")?),
            source: shelf.text("footer").unwrap_or_else(|| "YouTube Music".into()),
            ..Lyrics::default()
        })
    }

    pub async fn like(&self, app: &AppHandle, video: &str, liked: bool) -> Result<()> {
        let what = if liked { "like/like" } else { "like/removelike" };
        self.ask(app, what, json!({ "target": { "videoId": video } })).await?;
        Ok(())
    }

    pub async fn is_liked(&self, app: &AppHandle, video: &str) -> Result<bool> {
        let reply = self.ask(app, "next", json!({ "videoId": video, "isAudioOnly": true })).await?;
        Ok(reply.find("likeButtonRenderer")["likeStatus"] == "LIKE")
    }

    /// The signed-in person's name and picture.
    pub async fn account(&self, app: &AppHandle) -> Result<Option<Value>> {
        let client = player_page::client(app).await;
        if !client.is_some_and(|c| c.signed_in) {
            return Ok(None);
        }
        let reply = self.ask(app, "account/account_menu", json!({})).await?;
        let header = reply.find("activeAccountHeaderRenderer");
        Ok(Some(json!({
            "name": header.text("accountName").unwrap_or_else(|| "Signed in".into()),
            "image": header.string("accountPhoto.thumbnails.0.url"),
        })))
    }
}

/// Signs a request as the signed-in person, like the website does.
fn signature(secret: &str) -> String {
    let now = SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default().as_secs();
    let hash = Sha1::digest(format!("{now} {secret} {SITE}"));
    let hex: String = hash.iter().map(|byte| format!("{byte:02x}")).collect();
    format!("SAPISIDHASH {now}_{hex}")
}
