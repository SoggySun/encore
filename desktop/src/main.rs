//! Encore for Windows and Linux. Starts the app and lists what the interface can ask for.
//!
//! Each function marked `#[tauri::command]` can be called from the files in ui/, for
//! example `call("search", { query: "jazz" })`. README.md explains how it fits together.

// Without this, Windows opens a black console window next to the app.
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod lyrics;
mod models;
mod parser;
mod player_page;
mod youtube;

use models::{Item, Lyrics, Page, Queue};
use serde_json::Value;
use tauri::{AppHandle, Manager, State, WindowEvent};
use youtube::YouTube;

type Answer<T> = Result<T, String>;

#[tauri::command]
async fn open_page(app: AppHandle, yt: State<'_, YouTube>, browse_id: String, params: Option<String>) -> Answer<Page> {
    yt.page(&app, &browse_id, params).await
}

#[tauri::command]
async fn load_more(app: AppHandle, yt: State<'_, YouTube>, token: String) -> Answer<Page> {
    yt.more(&app, &token).await
}

#[tauri::command]
async fn all_tracks(app: AppHandle, yt: State<'_, YouTube>, token: String) -> Answer<Vec<Item>> {
    Ok(yt.all_tracks(&app, token).await)
}

#[tauri::command]
async fn search(app: AppHandle, yt: State<'_, YouTube>, query: String) -> Answer<Page> {
    yt.search(&app, &query).await
}

#[tauri::command]
async fn suggestions(app: AppHandle, yt: State<'_, YouTube>, text: String) -> Answer<Vec<String>> {
    yt.suggestions(&app, &text).await
}

#[tauri::command]
async fn get_queue(app: AppHandle, yt: State<'_, YouTube>, video_id: Option<String>, playlist_id: Option<String>) -> Answer<Queue> {
    yt.queue(&app, video_id, playlist_id).await
}

#[tauri::command]
async fn queue_more(app: AppHandle, yt: State<'_, YouTube>, token: String, playlist_id: Option<String>) -> Answer<Queue> {
    yt.queue_more(&app, &token, playlist_id).await
}

/// Timed lyrics if anyone has them, else YouTube Music's plain ones.
#[tauri::command]
async fn get_lyrics(app: AppHandle, yt: State<'_, YouTube>, track: Item, lyrics_id: Option<String>) -> Answer<Option<Lyrics>> {
    if let Some(timed) = lyrics::find(&yt.http, &track).await {
        return Ok(Some(timed));
    }
    Ok(match lyrics_id {
        Some(id) => yt.plain_lyrics(&app, &id).await,
        None => None,
    })
}

#[tauri::command]
async fn like(app: AppHandle, yt: State<'_, YouTube>, video_id: String, liked: bool) -> Answer<()> {
    yt.like(&app, &video_id, liked).await
}

#[tauri::command]
async fn is_liked(app: AppHandle, yt: State<'_, YouTube>, video_id: String) -> Answer<bool> {
    yt.is_liked(&app, &video_id).await
}

#[tauri::command]
async fn account(app: AppHandle, yt: State<'_, YouTube>) -> Answer<Option<Value>> {
    yt.account(&app).await
}

#[tauri::command]
async fn sign_in(app: AppHandle) -> Answer<()> {
    player_page::sign_in(&app).map_err(|e| e.to_string())
}

#[tauri::command]
async fn sign_out(app: AppHandle) -> Answer<()> {
    player_page::sign_out(&app).map_err(|e| e.to_string())
}

#[tauri::command]
async fn player(app: AppHandle, action: String, value: Option<Value>) -> Answer<()> {
    player_page::command(&app, &action, value.unwrap_or_default())
}

/// Tauri only sets the small icon in the title bar. Without the big one, the taskbar shows a blank default.
#[cfg(windows)]
fn set_taskbar_icon(window: windows_sys::Win32::Foundation::HWND) {
    use windows_sys::Win32::System::LibraryLoader::GetModuleHandleW;
    use windows_sys::Win32::UI::WindowsAndMessaging::{LoadImageW, SendMessageW, ICON_BIG, IMAGE_ICON, LR_DEFAULTSIZE, WM_SETICON};
    const APP_ICON: usize = 32512; // the number Tauri stores icons/icon.ico under
    // SAFETY: `window` is our own open window, and the icon is never freed.
    unsafe {
        let icon = LoadImageW(GetModuleHandleW(std::ptr::null()), APP_ICON as *const u16, IMAGE_ICON, 0, 0, LR_DEFAULTSIZE);
        if !icon.is_null() {
            SendMessageW(window, WM_SETICON, ICON_BIG as usize, icon as isize);
        }
    }
}

fn main() {
    let http = reqwest::Client::builder()
        .timeout(std::time::Duration::from_secs(20))
        .build()
        .expect("the system has no working TLS library");

    tauri::Builder::default()
        .manage(YouTube { http })
        .manage(player_page::Latest::default())
        .invoke_handler(tauri::generate_handler![
            open_page, load_more, all_tracks, search, suggestions, get_queue, queue_more,
            get_lyrics, like, is_liked, account, sign_in, sign_out, player
        ])
        .setup(|app| {
            #[cfg(windows)]
            if let Some(window) = app.get_webview_window("main") {
                set_taskbar_icon(window.hwnd()?.0);
            }
            Ok(player_page::create(app.handle())?)
        })
        .on_window_event(|window, event| {
            // The hidden player window would keep the app running after you close this one.
            if window.label() == "main" && matches!(event, WindowEvent::CloseRequested { .. }) {
                window.app_handle().exit(0);
            }
        })
        .run(tauri::generate_context!())
        .expect("Encore could not start");
}
