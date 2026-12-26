#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod catalog;
mod log;
mod seed;

use std::io::{BufRead, BufReader, Read, Write};
use std::os::windows::process::CommandExt;
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Output, Stdio};
use std::sync::{mpsc, Mutex};
use std::time::Duration;

use serde_json::{json, Value};
use tauri::menu::{Menu, MenuItem, PredefinedMenuItem};
use tauri::tray::{MouseButton, MouseButtonState, TrayIconBuilder, TrayIconEvent};
use tauri::{AppHandle, Emitter, Manager, RunEvent, State, WebviewWindowBuilder};

const CREATE_NO_WINDOW: u32 = 0x0800_0000;
/// A query that answers no more: a hung winget or choco would spin the window forever.
const QUERY_LIMIT: Duration = Duration::from_secs(300);

/// The running (or last) install/update or tweak batch. It lives here because the window may be closed to the
/// tray while it runs.
#[derive(Default)]
struct Job(Mutex<JobState>);

#[derive(Default)]
struct JobState {
    running: bool,
    action: String,
    /// Items in the batch, for the progress bar.
    total: usize,
    lines: Vec<String>,
    /// The queue ends after the current item.
    stopping: bool,
    killed: bool,
    /// The running engine, when it can be killed: an elevated child is out of reach.
    pid: Option<u32>,
}

fn default_folder() -> PathBuf {
    if cfg!(debug_assertions) {
        PathBuf::from(env!("CARGO_MANIFEST_DIR"))
            .join("..")
            .join("..")
    } else {
        // Same default folder as bootstrap.ps1.
        PathBuf::from(std::env::var_os("USERPROFILE").unwrap_or_default()).join("pc-config")
    }
}

/// Where the folder chosen in Ajustes is written.
fn folder_file() -> PathBuf {
    PathBuf::from(std::env::var_os("APPDATA").unwrap_or_default()).join("pc-config\\folder.txt")
}

/// Accepts a path as "Copy as path" pastes it, only if the scripts are there.
fn check_folder(text: &str) -> Result<PathBuf, String> {
    let path = PathBuf::from(text.trim().trim_matches('"'));
    if !path.is_absolute() {
        return Err("Informe o caminho completo da pasta.".into());
    }
    if !path.join("engine.ps1").is_file() || !path.join("apps.json").is_file() {
        return Err("Essa pasta não tem os scripts do PC-Config (engine.ps1 e apps.json).".into());
    }
    Ok(path)
}

/// The folder of the scripts: the chosen one (a clone elsewhere), while it still has them.
fn repo_root() -> PathBuf {
    std::fs::read_to_string(folder_file())
        .ok()
        .and_then(|text| check_folder(&text).ok())
        .unwrap_or_else(default_folder)
}

#[tauri::command]
fn get_folder() -> Value {
    let folder = repo_root();
    let custom = folder != default_folder();
    json!({ "folder": folder.display().to_string(), "custom": custom })
}

/// An empty `path` goes back to the default folder.
#[tauri::command]
fn set_folder(path: String) -> Result<(), String> {
    let file = folder_file();
    let fail = |e: std::io::Error| format!("pasta: {e}");
    if path.trim().is_empty() {
        return match std::fs::remove_file(file) {
            Err(e) if e.kind() != std::io::ErrorKind::NotFound => Err(fail(e)),
            _ => Ok(()),
        };
    }
    let folder = check_folder(&path)?;
    std::fs::create_dir_all(file.parent().ok_or("no folder")?).map_err(fail)?;
    std::fs::write(file, folder.display().to_string()).map_err(fail)?;
    log::write(&format!("scripts folder: {}", folder.display()));
    Ok(())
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

fn system_tool(name: &str) -> PathBuf {
    let system = std::env::var_os("SystemRoot").unwrap_or_else(|| "C:\\Windows".into());
    PathBuf::from(system).join("System32").join(name)
}

/// Ends a process and everything it started (winget, choco, the installer).
fn kill_tree(pid: u32) {
    let _ = Command::new(system_tool("taskkill.exe"))
        .args(["/PID", &pid.to_string(), "/T", "/F"])
        .creation_flags(CREATE_NO_WINDOW)
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status();
}

fn output_within(child: Child, limit: Duration) -> Result<Output, String> {
    let pid = child.id();
    let (sender, receiver) = mpsc::channel();
    std::thread::spawn(move || {
        let _ = sender.send(child.wait_with_output());
    });
    match receiver.recv_timeout(limit) {
        Ok(output) => output.map_err(|e| e.to_string()),
        Err(_) => {
            kill_tree(pid);
            let message = "O Windows demorou demais para responder. Tente de novo.".to_string();
            log::write(&message);
            Err(message)
        }
    }
}

/// Runs a query action and returns its single JSON object. Blocking.
fn run_json(args: &[&str]) -> Result<Value, String> {
    let child = engine(args)
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .map_err(|e| e.to_string())?;
    parse_output(output_within(child, QUERY_LIMIT)?)
}

/// Same, with `input` on the engine's standard input.
fn run_json_with(args: &[&str], input: &str) -> Result<Value, String> {
    let mut child = engine(args)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .map_err(|e| e.to_string())?;
    child
        .stdin
        .take()
        .ok_or("no stdin")?
        .write_all(input.as_bytes())
        .map_err(|e| e.to_string())?;
    parse_output(output_within(child, QUERY_LIMIT)?)
}

fn parse_output(output: Output) -> Result<Value, String> {
    let stderr = String::from_utf8_lossy(&output.stderr);
    let value: Value = serde_json::from_slice(&output.stdout).map_err(|e| {
        let message = format!("{e}: {stderr}");
        log::write(&format!("engine: {message}"));
        message
    })?;
    match value["error"].as_str() {
        Some(error) => {
            log::write(&format!("engine: {error}"));
            Err(error.to_string())
        }
        None => Ok(value),
    }
}

async fn blocking<T: Send + 'static>(
    task: impl FnOnce() -> Result<T, String> + Send + 'static,
) -> Result<T, String> {
    tauri::async_runtime::spawn_blocking(task)
        .await
        .map_err(|e| e.to_string())?
}

/// "manager:id" of every app of the list that has an update.
fn updatable(list: &Value) -> Vec<String> {
    list["categories"]
        .as_array()
        .into_iter()
        .flatten()
        .filter_map(|category| category["apps"].as_array())
        .flatten()
        .filter(|app| app["update"] == true)
        .filter_map(|app| {
            Some(format!(
                "{}:{}",
                app["manager"].as_str()?,
                app["id"].as_str()?
            ))
        })
        .collect()
}

/// Reads the list and shows the number of updates on the tray. Blocking.
fn refresh(app: &AppHandle) -> Result<Value, String> {
    let list = run_json(&["list"])?;
    if let Some(tray) = app.tray_by_id("main") {
        let tooltip = match updatable(&list).len() {
            0 => "PC-Config".to_string(),
            1 => "PC-Config: 1 atualização".to_string(),
            n => format!("PC-Config: {n} atualizações"),
        };
        let _ = tray.set_tooltip(Some(tooltip));
    }
    Ok(list)
}

fn push_line(app: &AppHandle, line: String) {
    log::write(&line);
    if let Ok(mut job) = app.state::<Job>().0.lock() {
        job.lines.push(line);
    }
    // Only a ping: the window asks for the whole state, so nothing is lost if it just opened.
    let _ = app.emit("job", ());
}

fn run_engine_job(app: &AppHandle, args: &[&str], killable: bool) -> Result<(), String> {
    let mut child = engine(args)
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .map_err(|e| e.to_string())?;
    if killable {
        if let Ok(mut job) = app.state::<Job>().0.lock() {
            job.pid = Some(child.id());
        }
    }
    // Read on the side: a full stderr pipe would stall the engine while stdout is being read.
    let stderr = child.stderr.take().map(|mut pipe| {
        std::thread::spawn(move || {
            let mut errors = String::new();
            let _ = pipe.read_to_string(&mut errors);
            errors
        })
    });
    for line in BufReader::new(child.stdout.take().ok_or("no stdout")?).lines() {
        push_line(app, line.map_err(|e| e.to_string())?);
    }
    let status = child.wait().map_err(|e| e.to_string())?;
    if status.success() {
        Ok(())
    } else {
        Err(stderr.and_then(|t| t.join().ok()).unwrap_or_default())
    }
}

/// Where the engine looks between two items to know it has to stop.
fn cancel_file() -> PathBuf {
    PathBuf::from(std::env::var_os("LOCALAPPDATA").unwrap_or_default()).join("pc-config\\cancel")
}

/// Elevated processes cannot be killed by this one: their queues only stop between items.
fn can_kill(action: &str, admin: bool) -> bool {
    !admin && !matches!(action, "apply" | "undo" | "restore" | "clean")
}

/// Starts a queue in the background. Only one at a time.
fn run_job(app: &AppHandle, action: &str, items: Vec<String>, admin: bool) -> Result<(), String> {
    // These change what is installed: the tray count follows.
    let apps = matches!(action, "install" | "update" | "uninstall" | "purge");
    let valid: fn(&str) -> bool = match action {
        // purge: uninstall and list what stayed behind; clean: remove what was listed.
        "install" | "update" | "uninstall" | "purge" => catalog::valid_item,
        "clean" => |item| item.len() == 12 && item.bytes().all(|b| b.is_ascii_hexdigit()),
        // The engine always elevates these, one UAC per batch.
        "apply" | "undo" => catalog::valid_tweak_id,
        "restore" => |item| item == "ponto-de-restauracao",
        "font" | "extensions" | "extensions-remove" => catalog::valid_plain_id,
        _ => return Err(format!("Ação desconhecida: {action}")),
    };
    if items.is_empty() || !items.iter().all(|item| valid(item)) {
        return Err("Lista de itens inválida.".into());
    }
    {
        let state = app.state::<Job>();
        let mut job = state.0.lock().map_err(|e| e.to_string())?;
        if job.running {
            return Err("Já há uma operação em andamento.".into());
        }
        job.running = true;
        job.action = action.to_string();
        job.total = items.len();
        job.lines.clear();
        job.stopping = false;
        job.killed = false;
        job.pid = None;
    }
    let _ = std::fs::remove_file(cancel_file());
    let _ = app.emit("job", ());
    log::write(&format!("job {action}: {}", items.join(",")));
    let app = app.clone();
    let action = action.to_string();
    std::thread::spawn(move || {
        let joined = items.join(",");
        let mut args = vec![action.as_str(), "-Items", joined.as_str()];
        if admin {
            args.push("-Admin");
        }
        let result = run_engine_job(&app, &args, can_kill(&action, admin));
        let killed = app.state::<Job>().0.lock().is_ok_and(|job| job.killed);
        if killed {
            let message = "Cancelado. O item em andamento pode ter ficado pela metade.";
            push_line(&app, json!({ "error": message }).to_string());
        } else if let Err(error) = result {
            if !error.trim().is_empty() {
                push_line(&app, json!({ "error": error }).to_string());
            }
        }
        if let Ok(mut job) = app.state::<Job>().0.lock() {
            job.running = false;
            job.pid = None;
        }
        log::write(&format!("job {action}: end"));
        let _ = app.emit("job", ());
        // With the window closed nobody else updates the tray count.
        if apps && app.get_webview_window("main").is_none() {
            let _ = refresh(&app);
        }
    });
    Ok(())
}

#[tauri::command]
async fn list_apps(app: AppHandle) -> Result<Value, String> {
    blocking(move || refresh(&app)).await
}

/// Popular apps to suggest, with what is already installed.
#[tauri::command]
async fn list_recommended() -> Result<Value, String> {
    blocking(|| run_json(&["recommended"])).await
}

#[tauri::command]
async fn search(source: String, query: String) -> Result<Value, String> {
    if !["winget", "msstore", "choco", "npm", "pypi"].contains(&source.as_str())
        || !catalog::valid_query(&query)
    {
        return Err("Busca inválida: use letras, números, espaço e . _ - + @ /".into());
    }
    blocking(move || run_json(&["search", "-Source", &source, "-Query", &query])).await
}

/// `apps`: [{ key, name }] of what is installed, as the list just said.
#[tauri::command]
async fn icons(apps: Value) -> Result<Value, String> {
    blocking(move || run_json_with(&["icons"], &apps.to_string())).await
}

#[tauri::command]
async fn list_tweaks() -> Result<Value, String> {
    blocking(|| run_json(&["tweaks"])).await
}

#[tauri::command]
async fn terminal_state() -> Result<Value, String> {
    blocking(|| run_json(&["terminal"])).await
}

/// Everything in `settings` is validated by the engine before the first write.
#[tauri::command]
async fn terminal_save(settings: Value) -> Result<Value, String> {
    blocking(move || run_json_with(&["terminal-save"], &settings.to_string())).await
}

/// A Nerd Font file, base64, to show the font before installing it. The engine downloads it.
#[tauri::command]
async fn font_preview(name: String) -> Result<Value, String> {
    if !catalog::valid_plain_id(&name) {
        return Err("Fonte inválida.".into());
    }
    blocking(move || run_json(&["font-preview", "-Items", &name])).await
}

/// The prompt as oh-my-posh prints it, ANSI colors included. The engine checks the theme.
#[tauri::command]
async fn terminal_prompt(theme: String) -> Result<Value, String> {
    blocking(move || {
        if theme.is_empty() {
            run_json(&["prompt"])
        } else {
            run_json(&["prompt", "-Query", &theme])
        }
    })
    .await
}

#[tauri::command]
async fn terminal_link() -> Result<Value, String> {
    blocking(|| run_json(&["terminal-link"])).await
}

#[tauri::command]
async fn personalize_state() -> Result<Value, String> {
    blocking(|| run_json(&["personalize"])).await
}

/// The engine checks the id and that the value is one of its options.
#[tauri::command]
async fn personalize_set(id: String, value: i64) -> Result<Value, String> {
    let request = json!({ "id": id, "value": value }).to_string();
    blocking(move || run_json_with(&["personalize-set"], &request)).await
}

#[tauri::command]
async fn restart_explorer() -> Result<Value, String> {
    blocking(|| run_json(&["explorer"])).await
}

#[tauri::command]
async fn vscode_state() -> Result<Value, String> {
    blocking(|| run_json(&["vscode"])).await
}

/// Most installed Marketplace extensions; `query` narrows them.
#[tauri::command]
async fn vscode_gallery(query: String) -> Result<Value, String> {
    if !query.is_empty() && !catalog::valid_query(&query) {
        return Err("Busca inválida: use letras, números, espaço e . _ - + @ /".into());
    }
    blocking(move || {
        if query.is_empty() {
            run_json(&["gallery"])
        } else {
            run_json(&["gallery", "-Query", &query])
        }
    })
    .await
}

#[tauri::command]
async fn vscode_diff() -> Result<Value, String> {
    blocking(|| run_json(&["vscode-diff"])).await
}

#[tauri::command]
async fn vscode_apply() -> Result<Value, String> {
    blocking(|| run_json(&["vscode-apply"])).await
}

#[tauri::command]
async fn vscode_export() -> Result<Value, String> {
    blocking(|| run_json(&["vscode-export"])).await
}

/// The button in the interface is the user's consent to download the module.
#[tauri::command]
async fn install_module() -> Result<Value, String> {
    blocking(|| run_json(&["module"])).await
}

#[tauri::command]
fn start_job(
    app: AppHandle,
    action: String,
    items: Vec<String>,
    admin: bool,
) -> Result<(), String> {
    run_job(&app, &action, items, admin)
}

#[tauri::command]
fn job_state(job: State<Job>) -> Result<Value, String> {
    let job = job.0.lock().map_err(|e| e.to_string())?;
    Ok(json!({
        "running": job.running, "action": job.action, "total": job.total, "lines": job.lines,
        "stopping": job.stopping, "forceable": job.pid.is_some(),
    }))
}

/// Stops the queue after the current item; `force` also kills what is running.
#[tauri::command]
fn cancel_job(app: AppHandle, force: bool) -> Result<(), String> {
    let file = cancel_file();
    let folder = file.parent().ok_or("no folder")?;
    std::fs::create_dir_all(folder).map_err(|e| e.to_string())?;
    std::fs::write(&file, "").map_err(|e| e.to_string())?;
    let kill = {
        let state = app.state::<Job>();
        let mut job = state.0.lock().map_err(|e| e.to_string())?;
        if !job.running {
            return Ok(());
        }
        job.stopping = true;
        let pid = if force { job.pid.take() } else { None };
        job.killed |= pid.is_some();
        pid
    };
    if let Some(pid) = kill {
        log::write("job: killed");
        kill_tree(pid);
    }
    let _ = app.emit("job", ());
    Ok(())
}

#[tauri::command]
fn parse_command(text: String) -> Result<Value, String> {
    let (manager, id) = catalog::parse_command(&text)?;
    Ok(json!({ "manager": manager, "id": id }))
}

/// Rewrites a file of the user. The old content stays as .bak, and a crash half way leaves the old
/// file instead of half of the new one.
fn edit_file(
    path: &Path,
    change: impl FnOnce(&str) -> Result<String, String>,
) -> Result<(), String> {
    let fail = |e: std::io::Error| format!("apps.json: {e}");
    let current = std::fs::read_to_string(path).map_err(fail)?;
    let edited = change(&current)?;
    std::fs::copy(path, path.with_extension("json.bak")).map_err(fail)?;
    let temp = path.with_extension("json.tmp");
    std::fs::write(&temp, edited).map_err(fail)?;
    std::fs::rename(&temp, path).map_err(fail)
}

fn edit_apps(change: impl FnOnce(&str) -> Result<String, String>) -> Result<(), String> {
    edit_file(&repo_root().join("apps.json"), change)
}

#[tauri::command]
fn add_app(
    category: String,
    manager: String,
    id: String,
    name: Option<String>,
) -> Result<(), String> {
    edit_apps(|json| catalog::add_entry(json, &category, &manager, &id, name.as_deref()))
}

#[tauri::command]
fn remove_app(category: String, manager: String, id: String) -> Result<(), String> {
    edit_apps(|json| catalog::remove_entry(json, &category, &manager, &id))
}

#[tauri::command]
fn move_app(from: String, to: String, manager: String, id: String) -> Result<(), String> {
    edit_apps(|json| catalog::move_entry(json, &from, &to, &manager, &id))
}

#[tauri::command]
fn add_category(name: String) -> Result<(), String> {
    edit_apps(|json| catalog::add_category(json, &name))
}

#[tauri::command]
fn remove_category(name: String) -> Result<(), String> {
    edit_apps(|json| catalog::remove_category(json, &name))
}

/// Saves a copy of the list in Downloads, without replacing an earlier one.
#[tauri::command]
fn export_apps(app: AppHandle) -> Result<String, String> {
    let list =
        std::fs::read(repo_root().join("apps.json")).map_err(|e| format!("apps.json: {e}"))?;
    let folder = app.path().download_dir().map_err(|e| e.to_string())?;
    let mut file = folder.join("pc-config-apps.json");
    for n in 2.. {
        if !file.exists() {
            break;
        }
        file = folder.join(format!("pc-config-apps ({n}).json"));
    }
    std::fs::write(&file, list).map_err(|e| e.to_string())?;
    Ok(file.display().to_string())
}

/// Checks a list file before anything changes.
#[tauri::command]
fn preview_import(text: String) -> Result<Value, String> {
    let current = std::fs::read_to_string(repo_root().join("apps.json"))
        .map_err(|e| format!("apps.json: {e}"))?;
    let (total, added, removed) = catalog::compare_lists(&current, &text)?;
    Ok(json!({ "total": total, "added": added, "removed": removed }))
}

#[tauri::command]
fn import_apps(text: String, replace: bool) -> Result<(), String> {
    edit_apps(|json| catalog::import_list(json, &text, replace))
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
            log::write(&format!("window: {e}"));
        }
    });
}

fn update_all(app: &AppHandle, admin: bool) {
    let app = app.clone();
    std::thread::spawn(move || {
        show_main(&app);
        let result = refresh(&app).and_then(|list| {
            let items = updatable(&list);
            if items.is_empty() {
                return Ok(());
            }
            run_job(&app, "update", items, admin)
        });
        if let Err(error) = result {
            log::write(&format!("update all: {error}"));
        }
    });
}

fn build_tray(app: &tauri::App) -> tauri::Result<()> {
    let item = |id: &str, text: &str| MenuItem::with_id(app, id, text, true, None::<&str>);
    let menu = Menu::with_items(
        app,
        &[
            &item("open", "Abrir")?,
            &item("check", "Verificar atualizações")?,
            &item("update", "Atualizar tudo")?,
            &item("update-admin", "Atualizar tudo como administrador")?,
            &PredefinedMenuItem::separator(app)?,
            &item("quit", "Sair")?,
        ],
    )?;
    let mut tray = TrayIconBuilder::with_id("main")
        .tooltip("PC-Config")
        .menu(&menu)
        .show_menu_on_left_click(false)
        .on_menu_event(|app, event| match event.id.as_ref() {
            "open" => show_main(app),
            "check" => {
                show_main(app);
                // An open window reloads; a new one loads by itself.
                let _ = app.emit("reload", ());
            }
            "update" => update_all(app, false),
            "update-admin" => update_all(app, true),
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
        .manage(Job::default())
        .setup(|app| {
            log::write("start");
            // The installed app carries the scripts; a dev build runs those of the repo.
            if !cfg!(debug_assertions) {
                let bundle = app.path().resource_dir()?.join("engine");
                // Not fatal: without the scripts each tab says what is missing.
                if let Err(e) = seed::seed(&bundle, &default_folder()) {
                    log::write(&format!("scripts: {e}"));
                }
            }
            Ok(build_tray(app)?)
        })
        .invoke_handler(tauri::generate_handler![
            list_apps,
            list_recommended,
            search,
            icons,
            get_folder,
            set_folder,
            list_tweaks,
            terminal_state,
            terminal_save,
            terminal_link,
            terminal_prompt,
            font_preview,
            personalize_state,
            personalize_set,
            restart_explorer,
            vscode_state,
            vscode_gallery,
            vscode_diff,
            vscode_apply,
            vscode_export,
            install_module,
            start_job,
            job_state,
            cancel_job,
            parse_command,
            export_apps,
            preview_import,
            import_apps,
            add_app,
            remove_app,
            move_app,
            add_category,
            remove_category
        ])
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

#[cfg(test)]
mod tests {
    use super::*;

    fn folder(name: &str) -> PathBuf {
        let path = std::env::temp_dir().join(format!("pc-config-{name}-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&path);
        std::fs::create_dir_all(&path).unwrap();
        path
    }

    #[test]
    fn editing_keeps_a_backup_and_a_refused_change_touches_nothing() {
        let file = folder("edit").join("apps.json");
        std::fs::write(&file, "old").unwrap();
        edit_file(&file, |_| Ok("new".into())).unwrap();
        assert_eq!(std::fs::read_to_string(&file).unwrap(), "new");
        let backup = file.with_extension("json.bak");
        assert_eq!(std::fs::read_to_string(&backup).unwrap(), "old");
        assert!(edit_file(&file, |_| Err("no".into())).is_err());
        assert_eq!(std::fs::read_to_string(&file).unwrap(), "new");
        assert_eq!(std::fs::read_to_string(&backup).unwrap(), "old");
    }

    #[test]
    fn a_query_that_hangs_is_ended() {
        let child = Command::new(system_tool("ping.exe"))
            .args(["-n", "30", "127.0.0.1"])
            .stdout(Stdio::piped())
            .spawn()
            .unwrap();
        let started = std::time::Instant::now();
        assert!(output_within(child, Duration::from_millis(500)).is_err());
        assert!(started.elapsed() < Duration::from_secs(10));
    }

    #[test]
    fn only_unelevated_queues_can_be_killed() {
        assert!(can_kill("install", false));
        assert!(!can_kill("install", true));
        assert!(!can_kill("apply", false));
    }

    #[test]
    fn a_scripts_folder_needs_the_scripts() {
        let path = folder("scripts");
        assert!(check_folder("relative\\folder").is_err());
        assert!(check_folder(path.to_str().unwrap()).is_err());
        std::fs::write(path.join("engine.ps1"), "").unwrap();
        std::fs::write(path.join("apps.json"), "{}").unwrap();
        let pasted = format!(" \"{}\" ", path.display());
        assert_eq!(check_folder(&pasted).unwrap(), path);
    }

    #[test]
    fn finds_what_has_an_update() {
        let list = json!({ "categories": [{ "apps": [
            { "manager": "winget", "id": "Git.Git", "update": true },
            { "manager": "choco", "id": "vlc", "update": false },
        ] }] });
        assert_eq!(updatable(&list), ["winget:Git.Git"]);
    }
}
