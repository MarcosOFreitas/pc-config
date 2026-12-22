#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

use std::io::{BufRead, BufReader};
use std::os::windows::process::CommandExt;
use std::path::PathBuf;
use std::process::{Command, Stdio};

use tauri::menu::{Menu, MenuItem};
use tauri::tray::{MouseButton, MouseButtonState, TrayIconBuilder, TrayIconEvent};
use tauri::{AppHandle, Emitter, Manager, RunEvent, WebviewWindowBuilder};

const CREATE_NO_WINDOW: u32 = 0x0800_0000;

fn repo_root() -> PathBuf {
    if cfg!(debug_assertions) {
        PathBuf::from(env!("CARGO_MANIFEST_DIR"))
            .join("..")
            .join("..")
    } else {
        // Same default folder as bootstrap.ps1.
        PathBuf::from(std::env::var_os("USERPROFILE").unwrap_or_default()).join("pc-config")
    }
}

/// Windows PowerShell 5.1 running engine.ps1. Arguments are passed one by one, never concatenated.
fn engine(args: &[&str]) -> Command {
    let system = std::env::var_os("SystemRoot").unwrap_or_else(|| "C:\\Windows".into());
    let mut command = Command::new(
        PathBuf::from(system).join("System32\\WindowsPowerShell\\v1.0\\powershell.exe"),
    );
    command
        .args([
            "-NoProfile",
            "-NonInteractive",
            "-ExecutionPolicy",
            "Bypass",
            "-File",
        ])
        .arg(repo_root().join("engine.ps1"))
        .arg("-Action")
        .args(args)
        // Inherited from pwsh 7, it makes 5.1 load the wrong modules.
        .env_remove("PSModulePath")
        .creation_flags(CREATE_NO_WINDOW);
    command
}

#[tauri::command]
async fn list_apps() -> Result<serde_json::Value, String> {
    tauri::async_runtime::spawn_blocking(|| {
        let output = engine(&["list"]).output().map_err(|e| e.to_string())?;
        if !output.status.success() {
            return Err(String::from_utf8_lossy(&output.stderr).into_owned());
        }
        serde_json::from_slice(&output.stdout)
            .map_err(|e| format!("{e}: {}", String::from_utf8_lossy(&output.stderr)))
    })
    .await
    .map_err(|e| e.to_string())?
}

/// Elevation self-test: relays each engine line to the interface as an "engine" event.
#[tauri::command]
async fn probe(app: AppHandle, admin: bool) -> Result<(), String> {
    tauri::async_runtime::spawn_blocking(move || {
        let args: &[&str] = if admin {
            &["probe", "-Admin"]
        } else {
            &["probe"]
        };
        let mut child = engine(args)
            .stdout(Stdio::piped())
            .stderr(Stdio::piped())
            .spawn()
            .map_err(|e| e.to_string())?;
        let stdout = child.stdout.take().ok_or("no stdout")?;
        let mut last = String::new();
        for line in BufReader::new(stdout).lines() {
            last = line.map_err(|e| e.to_string())?;
            app.emit("engine", &last).map_err(|e| e.to_string())?;
        }
        let output = child.wait_with_output().map_err(|e| e.to_string())?;
        if output.status.success() {
            Ok(())
        } else {
            Err(format!(
                "{last}\n{}",
                String::from_utf8_lossy(&output.stderr)
            ))
        }
    })
    .await
    .map_err(|e| e.to_string())?
}

/// Focuses the window, or builds it again if it was closed to the tray.
fn show_main(app: &AppHandle) {
    if let Some(window) = app.get_webview_window("main") {
        let _ = window.unminimize();
        let _ = window.set_focus();
        return;
    }
    let app = app.clone();
    // Building a window inside an event handler deadlocks on Windows (WebView2).
    std::thread::spawn(move || {
        let config = app.config().app.windows[0].clone();
        if let Err(e) = WebviewWindowBuilder::from_config(&app, &config).and_then(|b| b.build()) {
            eprintln!("window: {e}");
        }
    });
}

fn build_tray(app: &tauri::App) -> tauri::Result<()> {
    let open = MenuItem::with_id(app, "open", "Abrir", true, None::<&str>)?;
    let quit = MenuItem::with_id(app, "quit", "Sair", true, None::<&str>)?;
    let mut tray = TrayIconBuilder::new()
        .tooltip("PC-Config")
        .menu(&Menu::with_items(app, &[&open, &quit])?)
        .show_menu_on_left_click(false)
        .on_menu_event(|app, event| match event.id.as_ref() {
            "open" => show_main(app),
            "quit" => app.exit(0),
            _ => {}
        })
        .on_tray_icon_event(|tray, event| {
            if let TrayIconEvent::Click {
                button: MouseButton::Left,
                button_state: MouseButtonState::Up,
                ..
            } = event
            {
                show_main(tray.app_handle());
            }
        });
    if let Some(icon) = app.default_window_icon() {
        tray = tray.icon(icon.clone());
    }
    tray.build(app)?;
    Ok(())
}

fn main() {
    tauri::Builder::default()
        // Must be the first plugin. A second launch just shows the window.
        .plugin(tauri_plugin_single_instance::init(|app, _args, _cwd| {
            show_main(app)
        }))
        .setup(|app| Ok(build_tray(app)?))
        .invoke_handler(tauri::generate_handler![list_apps, probe])
        .build(tauri::generate_context!())
        .expect("failed to start")
        .run(|_app, event| {
            // Closing the last window destroys it (frees WebView2) but keeps the tray alive.
            // `code` is set only when "Sair" calls app.exit.
            if let RunEvent::ExitRequested {
                api, code: None, ..
            } = event
            {
                api.prevent_exit();
            }
        });
}
