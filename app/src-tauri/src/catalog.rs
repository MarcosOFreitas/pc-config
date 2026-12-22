//! Pure rules of the apps tab: what is a valid id, what a pasted command means and how
//! apps.json is edited. No I/O here.

use serde_json::Value;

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

/// "manager:id"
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

/// apps.json with one more entry at the end of `category`. Edits only the lines it needs, so the
/// hand-written layout (one entry per line) and the diff stay small.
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
    let apps: Value = serde_json::from_str(json).map_err(|e| format!("apps.json: {e}"))?;
    let categories = apps.as_object().ok_or("apps.json não é um objeto")?;
    if !categories.contains_key(category) {
        return Err(format!("Categoria desconhecida: {category}"));
    }
    let listed = categories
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

    let quote = |text: &str| Value::from(text).to_string();
    let mut entry = format!("    {{ {}: {}", quote(manager), quote(id));
    if let Some(name) = name.filter(|n| !n.is_empty() && *n != id) {
        entry.push_str(&format!(", \"nome\": {}", quote(name)));
    }
    entry.push_str(" }");

    let newline = if json.contains("\r\n") { "\r\n" } else { "\n" };
    let mut lines: Vec<String> = json.lines().map(String::from).collect();
    let header = format!("{}: [", quote(category));
    let start = lines
        .iter()
        .position(|line| line.trim() == header)
        .ok_or("apps.json fora do formato de uma entrada por linha")?;
    let end = lines[start..]
        .iter()
        .position(|line| line.trim_start().starts_with(']'))
        .map(|offset| start + offset)
        .ok_or("apps.json fora do formato de uma entrada por linha")?;
    if let Some(last) = (start + 1..end)
        .rev()
        .find(|&i| !lines[i].trim().is_empty())
    {
        if !lines[last].trim_end().ends_with(',') {
            lines[last].push(',');
        }
    }
    lines.insert(end, entry);
    let mut edited = lines.join(newline);
    if json.ends_with('\n') {
        edited.push_str(newline);
    }
    serde_json::from_str::<Value>(&edited).map_err(|e| format!("edição inválida: {e}"))?;
    Ok(edited)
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
}
