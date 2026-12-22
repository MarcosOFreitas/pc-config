//! The installed app brings the scripts with it and puts them where `repo_root` looks.

use std::fs;
use std::io;
use std::path::Path;

/// Edited by the person using the app (or exported from their machine): written once, never
/// replaced by a newer version of the app.
const USER_FILES: [&str; 3] = ["apps.json", "vscode", "windhawk"];

/// Copies `bundle` into `root`. A git clone is left alone: it is updated with `git pull`.
pub fn seed(bundle: &Path, root: &Path) -> io::Result<()> {
    if root.join(".git").exists() {
        return Ok(());
    }
    copy(bundle, root, Path::new(""))
}

fn copy(bundle: &Path, root: &Path, inside: &Path) -> io::Result<()> {
    for entry in fs::read_dir(bundle.join(inside))? {
        let entry = entry?;
        let relative = inside.join(entry.file_name());
        if entry.file_type()?.is_dir() {
            copy(bundle, root, &relative)?;
            continue;
        }
        let target = root.join(&relative);
        let new = fs::read(entry.path())?;
        if let Ok(old) = fs::read(&target) {
            if old == new || USER_FILES.iter().any(|file| relative.starts_with(file)) {
                continue;
            }
            // Someone may have changed a script by hand.
            let mut backup = target.clone().into_os_string();
            backup.push(".bak");
            fs::write(backup, old)?;
        }
        fs::create_dir_all(target.parent().unwrap_or(root))?;
        fs::write(target, new)?;
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn write(folder: &Path, name: &str, text: &str) {
        let file = folder.join(name);
        fs::create_dir_all(file.parent().unwrap()).unwrap();
        fs::write(file, text).unwrap();
    }

    fn folders(name: &str) -> (std::path::PathBuf, std::path::PathBuf) {
        let base =
            std::env::temp_dir().join(format!("pc-config-seed-{name}-{}", std::process::id()));
        let _ = fs::remove_dir_all(&base);
        let (bundle, root) = (base.join("bundle"), base.join("root"));
        write(&bundle, "engine.ps1", "new");
        write(&bundle, "themes/schemes.json", "new");
        write(&bundle, "apps.json", "new");
        write(&bundle, "vscode/settings.json", "new");
        (bundle, root)
    }

    fn read(folder: &Path, name: &str) -> String {
        fs::read_to_string(folder.join(name)).unwrap()
    }

    #[test]
    fn fills_an_empty_folder() {
        let (bundle, root) = folders("empty");
        seed(&bundle, &root).unwrap();
        for name in [
            "engine.ps1",
            "themes/schemes.json",
            "apps.json",
            "vscode/settings.json",
        ] {
            assert_eq!(read(&root, name), "new", "{name}");
        }
    }

    #[test]
    fn updates_scripts_with_a_backup_and_keeps_what_the_user_edits() {
        let (bundle, root) = folders("update");
        for name in ["engine.ps1", "apps.json", "vscode/settings.json"] {
            write(&root, name, "old");
        }
        seed(&bundle, &root).unwrap();
        assert_eq!(read(&root, "engine.ps1"), "new");
        assert_eq!(read(&root, "engine.ps1.bak"), "old");
        assert_eq!(read(&root, "apps.json"), "old");
        assert_eq!(read(&root, "vscode/settings.json"), "old");
    }

    #[test]
    fn leaves_a_git_clone_alone() {
        let (bundle, root) = folders("clone");
        write(&root, ".git/HEAD", "ref");
        write(&root, "engine.ps1", "mine");
        seed(&bundle, &root).unwrap();
        assert_eq!(read(&root, "engine.ps1"), "mine");
        assert!(!root.join("apps.json").exists());
    }
}
