//! Pure rules of the apps tab: what is a valid id, what a pasted command means and how
//! apps.json is edited. No I/O here.

use serde_json::{Map, Value};

pub const MANAGERS: [&str; 4] = ["winget", "choco", "npm", "uv"];

fn plain_id(id: &str, lowercase_only: bool) -> bool {
    let ok = |c: char| c.is_ascii_alphanumeric() && !(lowercase_only && c.is_ascii_uppercase());
    id.starts_with(ok)
        && id
            .chars()
            .all(|c| ok(c) || "._-".contains(c) || (!lowercase_only && c == '+'))
}

/// Same rule as engine.ps1 and install.ps1: ids end up as arguments of native tools.
pub fn valid_id(manager: &str, id: &str) -> bool {
    match manager {
        "npm" => match id.strip_prefix('@').map(|rest| rest.split_once('/')) {
            Some(Some((scope, name))) => plain_id(scope, true) && plain_id(name, true),
            Some(None) => false,
            None => plain_id(id, true),
        },
        "winget" | "choco" | "uv" => plain_id(id, false),
        _ => false,
    }
}

/// Id of an entry of tweaks.json. The engine also checks that it exists.
pub fn valid_tweak_id(id: &str) -> bool {
    id.starts_with(|c: char| c.is_ascii_alphanumeric())
        && id
            .chars()
            .all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || c == '-')
}

/// Font or VS Code extension id. The engine also checks that it is in its list.
pub fn valid_plain_id(id: &str) -> bool {
    id.starts_with(|c: char| c.is_ascii_alphanumeric())
        && id
            .chars()
            .all(|c| c.is_ascii_alphanumeric() || matches!(c, '.' | '_' | '-'))
}

/// "manager:id"
pub fn valid_item(item: &str) -> bool {
    item.split_once(':')
        .is_some_and(|(manager, id)| valid_id(manager, id))
}

pub fn valid_query(query: &str) -> bool {
    query.chars().count() <= 80
        && query.starts_with(|c: char| c.is_alphanumeric() || c == '@')
        && query
            .chars()
            .all(|c| c.is_alphanumeric() || " ._+@/-".contains(c))
}

fn is_store_id(id: &str) -> bool {
    let size = if id.starts_with('9') {
        12
    } else if id.starts_with("XP") {
        14
    } else {
        return false;
    };
    id.len() == size
        && id
            .chars()
            .all(|c| c.is_ascii_uppercase() || c.is_ascii_digit())
}

/// Extracts manager and package id from a pasted install command. The command is never run.
pub fn parse_command(text: &str) -> Result<(&'static str, String), String> {
    let mut tokens: Vec<&str> = text
        .split_whitespace()
        .map(|t| t.trim_matches(['"', '\'']))
        .filter(|t| !t.is_empty())
        .collect();
    // Prompts copied along: "PS C:\>", "$", ">".
    if tokens.first() == Some(&"PS") {
        let end = tokens
            .iter()
            .position(|t| t.ends_with('>'))
            .map_or(0, |i| i + 1);
        tokens.drain(..end);
    } else if matches!(tokens.first(), Some(&"$" | &">")) {
        tokens.remove(0);
    }
    let mut rest = tokens.into_iter();
    let tool = rest.next().unwrap_or("").to_ascii_lowercase();
    let tool = tool.trim_end_matches(".exe").trim_end_matches(".cmd");
    let mut rest: Vec<&str> = rest.collect();

    let (manager, verbs, value_flags): (&'static str, &[&str], &[&str]) = match tool {
        "winget" => (
            "winget",
            &["install", "add", "upgrade"],
            &[
                "--source",
                "-s",
                "--version",
                "-v",
                "--scope",
                "--location",
                "-l",
                "--architecture",
                "-a",
                "--installer-type",
                "--override",
                "--custom",
                "--locale",
                "--log",
                "-o",
                "--header",
            ],
        ),
        "choco" | "cinst" => (
            "choco",
            &["install", "upgrade"],
            &[
                "--version",
                "--source",
                "-s",
                "--params",
                "--install-arguments",
                "--ia",
            ],
        ),
        "npm" => ("npm", &["install", "i", "add"], &["--registry", "--prefix"]),
        "uv" => {
            if rest.first() != Some(&"tool") {
                return Err("Do uv, só `uv tool install <pacote>`.".into());
            }
            rest.remove(0);
            (
                "uv",
                &["install"],
                &[
                    "--python",
                    "-p",
                    "--from",
                    "--with",
                    "--index",
                    "--index-url",
                ],
            )
        }
        _ => return Err("Cole um comando winget, choco, npm ou uv tool install.".into()),
    };
    if tool != "cinst" {
        if !rest.first().is_some_and(|verb| verbs.contains(verb)) {
            return Err(format!("Esperava um comando de instalação do {manager}."));
        }
        rest.remove(0);
    }

    let mut ids = Vec::new();
    let mut explicit = None;
    let mut global = false;
    let mut tokens = rest.into_iter();
    while let Some(token) = tokens.next() {
        if manager == "winget" && (token == "--id" || token == "--package-id") {
            explicit = tokens.next();
        } else if let Some(value) = token.strip_prefix("--id=") {
            explicit = Some(value.trim_matches('"'));
        } else if manager == "winget"
            && ["--name", "--moniker", "--query", "-q", "-m", "--manifest"].contains(&token)
        {
            return Err("Use o ID do pacote (--id) ou a busca.".into());
        } else if value_flags.contains(&token) {
            tokens.next();
        } else if token == "-g" || token == "--global" {
            global = true;
        } else if !token.starts_with('-') {
            ids.push(token);
        }
    }
    ids.extend(explicit);
    let [id] = ids[..] else {
        return Err("Um pacote por vez: não achei exatamente um ID no comando.".into());
    };
    let mut id = id.to_string();
    if manager == "npm" {
        if !global {
            return Err("Só pacote global do npm (npm install -g).".into());
        }
        // "pkg@1.2" or "@scope/pkg@latest": the version is not kept.
        if let Some(at) = id.rfind('@').filter(|&at| at > 0) {
            id.truncate(at);
        }
    }
    if manager == "winget" && !id.contains('.') && !is_store_id(&id) {
        return Err(format!("\"{id}\" não parece um ID do winget. Use a busca."));
    }
    if !valid_id(manager, &id) {
        return Err(format!("ID inválido: {id}"));
    }
    Ok((manager, id))
}

/// shell.ps1 installs this category by name.
const PROTECTED_CATEGORY: &str = "Terminal";

type Apps = Map<String, Value>;

fn load(json: &str) -> Result<Apps, String> {
    let apps: Apps = serde_json::from_str(json).map_err(|e| format!("apps.json: {e}"))?;
    // Anything else would be dropped when the file is written back.
    let expected = apps.values().all(|category| {
        category
            .as_array()
            .is_some_and(|entries| entries.iter().all(Value::is_object))
    });
    if expected {
        Ok(apps)
    } else {
        Err("apps.json: esperava categorias com uma lista de apps".into())
    }
}

/// The hand-written layout of the file: one entry per line, so diffs stay small.
fn save(apps: &Apps, original: &str) -> String {
    let newline = if original.contains("\r\n") {
        "\r\n"
    } else {
        "\n"
    };
    let comma = format!(",{newline}");
    let quote = |text: &str| Value::from(text).to_string();
    let categories: Vec<String> = apps
        .iter()
        .map(|(name, entries)| {
            let lines: Vec<String> = entries
                .as_array()
                .into_iter()
                .flatten()
                .filter_map(Value::as_object)
                .map(|entry| {
                    let fields: Vec<String> = entry
                        .iter()
                        .map(|(key, value)| format!("{}: {value}", quote(key)))
                        .collect();
                    format!("    {{ {} }}", fields.join(", "))
                })
                .collect();
            let mut body = lines.join(&comma);
            if !body.is_empty() {
                body.push_str(newline);
            }
            format!("  {}: [{newline}{body}  ]", quote(name))
        })
        .collect();
    format!("{{{newline}{}{newline}}}{newline}", categories.join(&comma))
}

fn entries<'a>(apps: &'a mut Apps, category: &str) -> Result<&'a mut Vec<Value>, String> {
    apps.get_mut(category)
        .and_then(Value::as_array_mut)
        .ok_or_else(|| format!("Categoria desconhecida: {category}"))
}

fn take(apps: &mut Apps, category: &str, manager: &str, id: &str) -> Result<Value, String> {
    let list = entries(apps, category)?;
    let index = list
        .iter()
        .position(|entry| {
            entry[manager]
                .as_str()
                .is_some_and(|value| value.eq_ignore_ascii_case(id))
        })
        .ok_or_else(|| format!("{id} não está em {category}."))?;
    Ok(list.remove(index))
}

/// apps.json with one more entry at the end of `category`.
pub fn add_entry(
    json: &str,
    category: &str,
    manager: &str,
    id: &str,
    name: Option<&str>,
) -> Result<String, String> {
    if !MANAGERS.contains(&manager) || !valid_id(manager, id) {
        return Err(format!("Pacote inválido: {manager}:{id}"));
    }
    let mut apps = load(json)?;
    let listed = apps
        .values()
        .filter_map(Value::as_array)
        .flatten()
        .any(|entry| {
            entry[manager]
                .as_str()
                .is_some_and(|value| value.eq_ignore_ascii_case(id))
        });
    if listed {
        return Err(format!("{id} já está na lista."));
    }
    let mut entry = Map::new();
    entry.insert(manager.into(), id.into());
    if let Some(name) = name.filter(|n| !n.is_empty() && *n != id) {
        entry.insert("nome".into(), name.into());
    }
    entries(&mut apps, category)?.push(entry.into());
    Ok(save(&apps, json))
}

/// Takes an app off the list. Nothing is uninstalled.
pub fn remove_entry(json: &str, category: &str, manager: &str, id: &str) -> Result<String, String> {
    let mut apps = load(json)?;
    take(&mut apps, category, manager, id)?;
    Ok(save(&apps, json))
}

/// The whole entry goes along, with its fallback manager and name.
pub fn move_entry(
    json: &str,
    from: &str,
    to: &str,
    manager: &str,
    id: &str,
) -> Result<String, String> {
    let mut apps = load(json)?;
    let entry = take(&mut apps, from, manager, id)?;
    entries(&mut apps, to)?.push(entry);
    Ok(save(&apps, json))
}

fn valid_category(name: &str) -> bool {
    name.trim() == name
        && name.starts_with(char::is_alphanumeric)
        && name.chars().count() <= 30
        && name
            .chars()
            .all(|c| c.is_alphanumeric() || " -_&+".contains(c))
}

pub fn add_category(json: &str, name: &str) -> Result<String, String> {
    if !valid_category(name) {
        return Err("Nome de categoria: até 30 letras, números, espaço e - _ & +.".into());
    }
    let mut apps = load(json)?;
    // PowerShell refuses a file with keys that differ only in case.
    if apps.keys().any(|k| k.to_lowercase() == name.to_lowercase()) {
        return Err(format!("A categoria {name} já existe."));
    }
    apps.insert(name.into(), Value::Array(Vec::new()));
    Ok(save(&apps, json))
}

/// Removes the category and the apps listed in it.
pub fn remove_category(json: &str, name: &str) -> Result<String, String> {
    if name == PROTECTED_CATEGORY {
        return Err("A categoria Terminal é usada pelo shell.ps1 e não pode ser excluída.".into());
    }
    let mut apps = load(json)?;
    entries(&mut apps, name)?;
    apps.retain(|category, _| category != name);
    Ok(save(&apps, json))
}

/// An imported file comes from anywhere and its ids become arguments of native tools: every
/// part of it is checked, and one bad entry refuses the whole file.
fn load_imported(json: &str) -> Result<Apps, String> {
    if json.len() > 200_000 {
        return Err("Arquivo grande demais para uma lista de apps.".into());
    }
    let apps = load(json.trim_start_matches('\u{feff}'))
        .map_err(|_| "O arquivo não é uma lista de apps do PC-Config.".to_string())?;
    let mut names = Vec::new();
    for (name, category) in &apps {
        let lower = name.to_lowercase();
        if !valid_category(name) || names.contains(&lower) {
            return Err(format!("Categoria inválida no arquivo: {name:?}"));
        }
        names.push(lower);
        for entry in category.as_array().into_iter().flatten() {
            let fields = entry.as_object();
            let ok = fields.is_some_and(|fields| {
                !managed(entry).is_empty()
                    && fields.iter().all(|(key, value)| match key.as_str() {
                        "nome" => value.as_str().is_some_and(|text| {
                            text.chars().count() <= 80 && !text.chars().any(char::is_control)
                        }),
                        "opcional" => value.is_boolean(),
                        manager => {
                            MANAGERS.contains(&manager)
                                && value.as_str().is_some_and(|id| valid_id(manager, id))
                        }
                    })
            });
            if !ok {
                return Err(format!("Entrada inválida em {name}: {entry}"));
            }
        }
    }
    Ok(apps)
}

/// The packages an entry names, comparable across lists.
fn managed(entry: &Value) -> Vec<String> {
    MANAGERS
        .iter()
        .filter_map(|m| {
            entry[*m]
                .as_str()
                .map(|id| format!("{m}:{}", id.to_lowercase()))
        })
        .collect()
}

fn all_managed(apps: &Apps) -> Vec<String> {
    apps.values()
        .filter_map(Value::as_array)
        .flatten()
        .flat_map(managed)
        .collect()
}

fn missing_from(apps: &Apps, other: &Apps) -> usize {
    let known = all_managed(other);
    apps.values()
        .filter_map(Value::as_array)
        .flatten()
        .filter(|entry| !managed(entry).iter().any(|id| known.contains(id)))
        .count()
}

/// What importing would do: apps in the file, new ones, and ones only the current list has.
pub fn compare_lists(current: &str, incoming: &str) -> Result<(usize, usize, usize), String> {
    let (old, new) = (load(current)?, load_imported(incoming)?);
    let total = new.values().filter_map(Value::as_array).map(Vec::len).sum();
    Ok((total, missing_from(&new, &old), missing_from(&old, &new)))
}

/// apps.json after importing a list: added to the current one, or in its place.
pub fn import_list(current: &str, incoming: &str, replace: bool) -> Result<String, String> {
    let new = load_imported(incoming)?;
    let mut apps = if replace { Apps::new() } else { load(current)? };
    let mut known = all_managed(&apps);
    for (name, category) in new {
        // PowerShell refuses keys that differ only in case.
        let name = apps
            .keys()
            .find(|k| k.to_lowercase() == name.to_lowercase())
            .cloned()
            .unwrap_or(name);
        let target = apps.entry(name).or_insert_with(|| Value::Array(Vec::new()));
        for entry in category.as_array().into_iter().flatten() {
            let ids = managed(entry);
            if !ids.iter().any(|id| known.contains(id)) {
                known.extend(ids);
                if let Some(list) = target.as_array_mut() {
                    list.push(entry.clone());
                }
            }
        }
    }
    if !apps.contains_key(PROTECTED_CATEGORY) {
        apps.insert(PROTECTED_CATEGORY.into(), Value::Array(Vec::new()));
    }
    Ok(save(&apps, current))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn parsed(command: &str) -> Option<(&'static str, String)> {
        parse_command(command).ok()
    }

    #[test]
    fn plain_ids() {
        for id in [
            "JetBrainsMono",
            "charliermarsh.ruff",
            "dbaeumer.vscode-eslint",
        ] {
            assert!(valid_plain_id(id), "{id}");
        }
        for id in ["", "--force", "a b", "a;calc", "a&calc"] {
            assert!(!valid_plain_id(id), "{id}");
        }
    }

    #[test]
    fn parses_install_commands() {
        let cases = [
            (
                r#"winget install --id "Git.Git" --exact --source winget --accept-source-agreements --silent --force"#,
                "winget",
                "Git.Git",
            ),
            (
                "PS C:\\> winget install -e Obsidian.Obsidian",
                "winget",
                "Obsidian.Obsidian",
            ),
            (
                "winget install 9NKSQGP7F2NH -s msstore",
                "winget",
                "9NKSQGP7F2NH",
            ),
            ("choco install vlc -y --version 3.0.20", "choco", "vlc"),
            ("cinst wget", "choco", "wget"),
            (
                "npm i -g @anthropic-ai/claude-code@latest",
                "npm",
                "@anthropic-ai/claude-code",
            ),
            ("$ npm install --global prettier@3", "npm", "prettier"),
            ("uv tool install --python 3.13 ruff", "uv", "ruff"),
        ];
        for (command, manager, id) in cases {
            assert_eq!(
                parsed(command),
                Some((manager, id.to_string())),
                "{command}"
            );
        }
    }

    #[test]
    fn rejects_what_is_not_one_safe_package() {
        for command in [
            "",
            "rm -rf /",
            "winget install vscode",
            "winget install --name Firefox",
            "npm install prettier",
            "npm i -g a b",
            "uv pip install requests",
            "choco install vlc;calc",
            "npm i -g x&calc",
            "winget uninstall Git.Git",
        ] {
            assert!(parsed(command).is_none(), "{command}");
        }
    }

    #[test]
    fn validates_items_and_queries() {
        assert!(valid_item("winget:Notepad++.Notepad++"));
        assert!(valid_item("npm:@scope/pkg"));
        for item in [
            "winget:",
            "winget:a b",
            "winget:-x",
            "scoop:git",
            "npm:@scope",
            "npm:a/b",
        ] {
            assert!(!valid_item(item), "{item}");
        }
        assert!(valid_query("visual studio code"));
        for query in ["", "--registry", "a&calc", "a\nb", "%PATH%"] {
            assert!(!valid_query(query), "{query}");
        }
    }

    const APPS: &str = "{\r\n  \"Dev\": [\r\n    { \"winget\": \"Git.Git\" }\r\n  ],\r\n  \"Python\": [\r\n  ]\r\n}\r\n";

    #[test]
    fn adds_one_line_and_keeps_the_rest() {
        let edited = add_entry(APPS, "Dev", "npm", "prettier", None).unwrap();
        assert_eq!(
            edited,
            APPS.replace(
                "{ \"winget\": \"Git.Git\" }",
                "{ \"winget\": \"Git.Git\" },\r\n    { \"npm\": \"prettier\" }"
            )
        );
        let empty = add_entry(APPS, "Python", "winget", "9NKSQGP7F2NH", Some("Zap \"x\"")).unwrap();
        assert!(empty.contains("\"Python\": [\r\n    { \"winget\": \"9NKSQGP7F2NH\", \"nome\": \"Zap \\\"x\\\"\" }\r\n  ]"));
    }

    #[test]
    fn refuses_duplicates_unknown_category_and_bad_ids() {
        assert!(add_entry(APPS, "Dev", "winget", "git.git", None).is_err());
        assert!(add_entry(APPS, "Nada", "npm", "x", None).is_err());
        assert!(add_entry(APPS, "Dev", "npm", "x y", None).is_err());
    }

    #[test]
    fn edits_the_real_apps_json() {
        let real = include_str!("../../../apps.json");
        for category in serde_json::from_str::<Value>(real)
            .unwrap()
            .as_object()
            .unwrap()
            .keys()
        {
            let edited = add_entry(real, category, "npm", "pc-config-test", None).unwrap();
            assert_eq!(
                edited.lines().count(),
                real.lines().count() + 1,
                "{category}"
            );
        }
    }

    #[test]
    fn writes_the_real_apps_json_byte_for_byte() {
        let real = include_str!("../../../apps.json");
        assert_eq!(save(&load(real).unwrap(), real), real);
    }

    const MINE: &str =
        "{\n  \"Terminal\": [\n    { \"winget\": \"Git.Git\", \"choco\": \"git\" }\n  ]\n}\n";
    const THEIRS: &str = "\u{feff}{ \"terminal\": [ { \"choco\": \"GIT\" }, { \"winget\": \"Neovim.Neovim\", \"nome\": \"Neovim\" } ], \"Jogos\": [ { \"npm\": \"@a/b\", \"opcional\": true } ] }";

    #[test]
    fn importing_adds_only_what_is_new() {
        assert_eq!(compare_lists(MINE, THEIRS).unwrap(), (3, 2, 0));
        let merged = import_list(MINE, THEIRS, false).unwrap();
        assert!(merged.contains("Git.Git") && !merged.contains("GIT"));
        assert!(merged.contains("Neovim.Neovim") && merged.contains("\"Jogos\""));
        assert!(!merged.contains("\"terminal\""));
        assert_eq!(import_list(&merged, THEIRS, false).unwrap(), merged);
    }

    #[test]
    fn replacing_keeps_the_category_the_shell_needs() {
        let replaced = import_list(MINE, "{ \"Jogos\": [] }", true).unwrap();
        assert!(!replaced.contains("Git.Git"));
        assert!(replaced.contains("\"Terminal\""));
        assert_eq!(compare_lists(MINE, "{ \"Jogos\": [] }").unwrap(), (0, 0, 1));
    }

    #[test]
    fn exporting_and_importing_the_real_list_changes_nothing() {
        let real = include_str!("../../../apps.json");
        assert_eq!(import_list(real, real, false).unwrap(), real);
        assert_eq!(import_list(real, real, true).unwrap(), real);
    }

    #[test]
    fn the_suggestions_are_a_valid_list() {
        assert!(load_imported(include_str!("../../../recommended.json")).is_ok());
    }

    #[test]
    fn refuses_a_file_with_anything_unsafe() {
        for bad in [
            "not json",
            "[]",
            r#"{ "A": [ { "winget": "x; calc" } ] }"#,
            r#"{ "A": [ { "winget": "--source" } ] }"#,
            r#"{ "A": [ { "winget": "A.B", "run": "calc" } ] }"#,
            r#"{ "A": [ { "nome": "no package" } ] }"#,
            r#"{ "A": [ { "winget": 1 } ] }"#,
            r#"{ "../x": [] }"#,
            r#"{ "A": [], "a": [] }"#,
        ] {
            assert!(import_list(MINE, bad, false).is_err(), "{bad}");
        }
    }

    #[test]
    fn creates_fills_and_removes_a_category() {
        let created = add_category(APPS, "Streaming & TV").unwrap();
        let moved = move_entry(&created, "Dev", "Streaming & TV", "winget", "git.git").unwrap();
        assert!(moved.contains("\"Dev\": [\r\n  ]"));
        assert!(moved.contains("\"Streaming & TV\": [\r\n    { \"winget\": \"Git.Git\" }\r\n  ]"));
        let emptied = remove_entry(&moved, "Streaming & TV", "winget", "Git.Git").unwrap();
        assert!(!emptied.contains("Git.Git"));
        assert_eq!(remove_category(&created, "Streaming & TV").unwrap(), APPS);
    }

    #[test]
    fn refuses_bad_category_changes() {
        for name in ["", " x", "x ", "-x", "dev", "a\"b", "a,b", &"x".repeat(31)] {
            assert!(add_category(APPS, name).is_err(), "{name}");
        }
        let shell = add_category(APPS, "Terminal").unwrap();
        assert!(remove_category(&shell, "Terminal").is_err());
        assert!(remove_category(APPS, "Nada").is_err());
        assert!(remove_entry(APPS, "Python", "winget", "Git.Git").is_err());
        assert!(move_entry(APPS, "Dev", "Nada", "winget", "Git.Git").is_err());
        assert!(add_category("{ \"$schema\": \"x\" }", "Ok").is_err());
    }
}
