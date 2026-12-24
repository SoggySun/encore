//! The hidden window that runs music.youtube.com.
//!
//! YouTube's own player inside that page makes the sound. Encore only sends it simple
//! commands (load, play, seek) and asks it several times a second what it is doing.
//! The same window is shown when you sign in to Google.

use serde::Deserialize;
use serde_json::{json, Value};
use std::sync::Mutex;
use std::time::Duration;
use tauri::webview::NewWindowResponse;
use tauri::{AppHandle, Emitter, Manager, Url, WebviewUrl, WebviewWindow, WebviewWindowBuilder, WindowEvent};

pub const SITE: &str = "https://music.youtube.com";
const SCRIPT: &str = include_str!("player_script.js");

const SIGN_IN: &str = "https://accounts.google.com/ServiceLogin?service=youtube&ltmpl=music&passive=true&continue=\
    https%3A%2F%2Fwww.youtube.com%2Fsignin%3Faction_handle_signin%3Dtrue%26app%3Ddesktop%26next%3Dhttps%253A%252F%252Fmusic.youtube.com%252F";

/// What the page says about itself. Every request to YouTube Music needs it.
#[derive(Clone, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Client {
    pub version: String,
    pub visitor: Option<String>,
    pub language: Option<String>,
    pub country: Option<String>,
    pub signed_in: bool,
    pub page_id: Option<String>,
    pub user_agent: String,
}

/// The last thing the page told us.
#[derive(Default)]
pub struct Latest {
    client: Mutex<Option<Client>>,
    player: Mutex<Value>,
}

pub fn create(app: &AppHandle) -> tauri::Result<()> {
    let window = WebviewWindowBuilder::new(app, "player", WebviewUrl::External(address(SITE)))
        .title("Sign in to YouTube Music")
        .inner_size(1000.0, 760.0)
        .visible(false)
        .initialization_script(SCRIPT)
        // Only Google's own pages may open here.
        .on_navigation(|url| url.scheme() == "about" || url.host_str().is_some_and(is_google))
        .on_new_window(|_, _| NewWindowResponse::Deny);

    // Google refuses to sign in from a web view it doesn't recognise as a browser.
    #[cfg(target_os = "macos")]
    let window = window
        .user_agent("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.6 Safari/605.1.15")
        .background_throttling(tauri::utils::config::BackgroundThrottlingPolicy::Disabled);

    // Edge slows down windows nobody can see, and tauri.conf.json tells it not to. Both
    // windows must use the same arguments, or Windows refuses to open the second one.
    #[cfg(windows)]
    let window = match &app.config().app.windows[0].additional_browser_args {
        Some(arguments) => window.additional_browser_args(arguments),
        None => window,
    };
    let window = window.build()?;

    // Closing the sign-in window only hides it: the music lives in there.
    let hidden = window.clone();
    window.on_window_event(move |event| {
        if let WindowEvent::CloseRequested { api, .. } = event {
            api.prevent_close();
            let _ = hidden.hide();
            let _ = hidden.navigate(address(SITE));
        }
    });

    tauri::async_runtime::spawn(async move {
        loop {
            tokio::time::sleep(Duration::from_millis(200)).await;
            let app = window.app_handle().clone();
            let _ = window.eval_with_callback("window.__encore ? window.__encore.read() : null", move |answer| heard(&app, &answer));
        }
    });
    Ok(())
}

fn is_google(host: &str) -> bool {
    let sites = ["google.com", "youtube.com", "gstatic.com", "googleusercontent.com", "googleapis.com", "recaptcha.net"];
    sites.iter().any(|site| host == *site || host.ends_with(&format!(".{site}")))
        // Google also passes sign-ins through its own site for your country.
        || host.strip_prefix("accounts.google.").is_some_and(|country| country.len() <= 6)
}

fn address(url: &str) -> Url {
    url.parse().expect("the addresses in this file are valid")
}

/// Handles one answer from the page's read() function.
fn heard(app: &AppHandle, answer: &str) {
    // The answer is JSON inside a JSON string.
    let Ok(text) = serde_json::from_str::<String>(answer) else { return };
    let Ok(news) = serde_json::from_str::<Value>(&text) else { return };
    let latest = app.state::<Latest>();

    if let Ok(client) = serde_json::from_value::<Client>(news["client"].clone()) {
        let signed_in = client.signed_in;
        let before = latest.client.lock().unwrap().replace(client).map(|c| c.signed_in);
        if before.is_some_and(|before| before != signed_in) {
            let _ = app.emit_to("main", "account-changed", ());
            if signed_in {
                let _ = window(app).hide();
            }
        }
    }

    let mut player = latest.player.lock().unwrap();
    let has_events = news["events"].as_array().is_some_and(|e| !e.is_empty());
    // A song YouTube refuses reports the same thing for ever, and the interface acts on it
    // only after a few seconds. So that one is repeated.
    let is_refused = news["player"]["problem"].is_string();
    if has_events || is_refused || *player != news["player"] {
        *player = news["player"].clone();
        let _ = app.emit_to("main", "player", json!({ "player": news["player"], "events": news["events"] }));
    }
}

fn window(app: &AppHandle) -> WebviewWindow {
    app.get_webview_window("player").expect("the player window is never closed")
}

/// Waits for the page to start, for up to 15 seconds.
pub async fn client(app: &AppHandle) -> Option<Client> {
    for _ in 0..150 {
        let client = app.state::<Latest>().client.lock().unwrap().clone();
        if client.is_some() {
            return client;
        }
        tokio::time::sleep(Duration::from_millis(100)).await;
    }
    None
}

/// The page's cookies, which prove who is signed in.
pub fn cookies(app: &AppHandle) -> Vec<(String, String)> {
    // Not cookies_for_url: on macOS it leaves out the ones for all of youtube.com,
    // and those hold the sign-in.
    let cookies = window(app).cookies().unwrap_or_default();
    cookies
        .iter()
        .filter(|c| c.domain().is_some_and(belongs_to_site))
        .map(|c| (c.name().to_owned(), c.value().to_owned()))
        .collect()
}

fn belongs_to_site(cookie_domain: &str) -> bool {
    matches!(cookie_domain.trim_start_matches('.'), "youtube.com" | "music.youtube.com")
}

/// Sends the player a command, such as `command(app, "seek", 42)`.
pub fn command(app: &AppHandle, action: &str, value: Value) -> Result<(), String> {
    let script = match action {
        "load" => format!("load({}, null, {})", value["videoId"], value["start"].as_f64().unwrap_or(0.0)),
        "play" | "pause" => format!("{action}()"),
        "seek" | "volume" => format!("{action}({})", value.as_f64().unwrap_or(0.0)),
        "loop" => format!("setLoop({})", value == true),
        // Title, artist, album and art, for the overlay the media keys show.
        "nowplaying" => format!("nowPlaying({value})"),
        _ => return Err(format!("Unknown player command: {action}")),
    };
    window(app).eval(format!("window.__encore && window.__encore.{script}")).map_err(|e| e.to_string())
}

pub fn sign_in(app: &AppHandle) -> tauri::Result<()> {
    let window = window(app);
    window.navigate(address(SIGN_IN))?;
    window.show()?;
    window.set_focus()
}

pub fn sign_out(app: &AppHandle) -> tauri::Result<()> {
    window(app).navigate(address(&format!("{SITE}/logout")))
}

#[cfg(test)]
mod tests {
    use super::{belongs_to_site, is_google};

    #[test]
    fn only_youtube_cookies_are_sent() {
        assert!(belongs_to_site(".youtube.com") && belongs_to_site("music.youtube.com"));
        assert!(!belongs_to_site(".google.com") && !belongs_to_site("notyoutube.com"));
    }

    #[test]
    fn only_google_pages_open() {
        assert!(is_google("music.youtube.com") && is_google("accounts.google.com") && is_google("accounts.google.co.uk"));
        assert!(!is_google("example.com") && !is_google("notgoogle.com") && !is_google("google.com.example.com"));
    }
}
