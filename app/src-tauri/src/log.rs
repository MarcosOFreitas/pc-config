//! %LOCALAPPDATA%\pc-config\logs\app.log. The installed app has no console: without this a failure
//! leaves no trace.

use std::fs;
use std::io::Write;
use std::path::{Path, PathBuf};
use std::time::{SystemTime, UNIX_EPOCH};

/// One older file is kept, so the log never grows past twice this.
const LIMIT: u64 = 1_000_000;

pub fn write(message: &str) {
    // cargo test must not write into the log of the person.
    if cfg!(test) {
        return;
    }
    if let Some(folder) = std::env::var_os("LOCALAPPDATA") {
        let file = PathBuf::from(folder).join("pc-config\\logs\\app.log");
        // Nowhere left to report a log that cannot be written.
        let _ = append(&file, message);
    }
}

fn append(file: &Path, message: &str) -> std::io::Result<()> {
    if let Some(folder) = file.parent() {
        fs::create_dir_all(folder)?;
    }
    if fs::metadata(file).is_ok_and(|m| m.len() > LIMIT) {
        fs::rename(file, file.with_extension("old.log"))?;
    }
    let mut out = fs::OpenOptions::new()
        .create(true)
        .append(true)
        .open(file)?;
    let seconds = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_or(0, |d| d.as_secs());
    writeln!(
        out,
        "{} {}",
        stamp(seconds),
        message.replace(['\r', '\n'], " ")
    )
}

/// "2026-12-26 14:05:09Z". UTC: std knows nothing about time zones.
fn stamp(seconds: u64) -> String {
    let (days, rest) = (seconds / 86_400, seconds % 86_400);
    // Howard Hinnant's civil_from_days, for dates after 1970.
    let z = days + 719_468;
    let (era, doe) = (z / 146_097, z % 146_097);
    let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let day = doy - (153 * mp + 2) / 5 + 1;
    let month = if mp < 10 { mp + 3 } else { mp - 9 };
    let year = yoe + era * 400 + u64::from(month <= 2);
    format!(
        "{year:04}-{month:02}-{day:02} {:02}:{:02}:{:02}Z",
        rest / 3600,
        rest / 60 % 60,
        rest % 60
    )
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn stamps_dates() {
        assert_eq!(stamp(0), "1970-01-01 00:00:00Z");
        assert_eq!(stamp(951_782_400), "2000-02-29 00:00:00Z");
        assert_eq!(stamp(1_798_293_909), "2026-12-26 14:05:09Z");
    }

    #[test]
    fn keeps_one_line_per_message_and_rotates() {
        let folder = std::env::temp_dir().join(format!("pc-config-log-{}", std::process::id()));
        let _ = fs::remove_dir_all(&folder);
        let file = folder.join("app.log");
        append(&file, "a\nb").unwrap();
        assert!(fs::read_to_string(&file).unwrap().ends_with("Z a b\n"));
        fs::write(&file, vec![b'x'; LIMIT as usize + 1]).unwrap();
        append(&file, "new").unwrap();
        assert!(folder.join("app.old.log").exists());
        assert!(fs::metadata(&file).unwrap().len() < 100);
    }
}
