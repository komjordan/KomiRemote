//! Redacts secrets in process arguments before they are written to a log.
//! Parsing of the real command line must keep using the original values.
//!
//! The Sciter UI is the production caller (`ui.rs`). That module is omitted from
//! flutter builds, so this file stays compiled for the helper and its tests.
#![allow(dead_code)]

const REDACTED: &str = "<redacted>";

/// Returns a copy of `args` safe to print. Secret flag values are replaced.
/// The input is not modified.
pub fn redact_launch_args<S: AsRef<str>>(args: &[S]) -> Vec<String> {
    let mut out = Vec::with_capacity(args.len());
    let mut mask_next = false;
    for arg in args {
        let arg = arg.as_ref();
        if mask_next {
            out.push(REDACTED.to_owned());
            mask_next = false;
            continue;
        }
        if let Some((flag, _)) = split_flag_assignment(arg) {
            if is_secret_launch_flag(flag) {
                out.push(format!("{flag}={REDACTED}"));
                continue;
            }
        }
        out.push(redact_embedded_secrets(arg));
        if is_secret_launch_flag(arg) {
            mask_next = true;
        }
    }
    out
}

/// True for `--password`, `-p`, `--token`, `--key`, `--config`, `--set-password`,
/// and any flag whose name contains `password`, `passwd`, `secret`, or `token`.
/// Benign flags such as `--connect` and `--port-forward` are not secret.
pub fn is_secret_launch_flag(arg: &str) -> bool {
    if !arg.starts_with('-') {
        return false;
    }
    let name = match arg.split_once('=') {
        Some((name, _)) if !name.is_empty() => name,
        _ => arg,
    };
    let lower = name.to_ascii_lowercase();
    if matches!(
        lower.as_str(),
        "--password" | "-p" | "--token" | "--key" | "--config" | "--set-password"
    ) {
        return true;
    }
    lower.contains("password")
        || lower.contains("passwd")
        || lower.contains("secret")
        || lower.contains("token")
}

fn split_flag_assignment(arg: &str) -> Option<(&str, &str)> {
    if !arg.starts_with('-') {
        return None;
    }
    let eq = arg.find('=')?;
    if eq == 0 {
        return None;
    }
    Some((&arg[..eq], &arg[eq + 1..]))
}

fn redact_embedded_secrets(input: &str) -> String {
    redact_assignments(&redact_json_secrets(input))
}

fn is_sensitive_name(name: &str) -> bool {
    let lower = name.to_ascii_lowercase();
    let stripped = lower.trim_start_matches('-');
    if stripped.is_empty() {
        return false;
    }
    if stripped == "key" || stripped == "config" {
        return true;
    }
    stripped.contains("password")
        || stripped.contains("passwd")
        || stripped.contains("secret")
        || stripped.contains("token")
}

fn redact_assignments(input: &str) -> String {
    let bytes = input.as_bytes();
    let mut out = String::with_capacity(input.len());
    let mut i = 0;
    while i < bytes.len() {
        let Some(rel) = input[i..].find('=') else {
            out.push_str(&input[i..]);
            break;
        };
        let eq = i + rel;
        let mut name_start = eq;
        while name_start > i && is_name_byte(bytes[name_start - 1]) {
            name_start -= 1;
        }
        let boundary_ok = name_start == i || is_param_boundary(bytes[name_start - 1]);
        let name = &input[name_start..eq];
        if boundary_ok && is_sensitive_name(name) {
            out.push_str(&input[i..=eq]);
            out.push_str(REDACTED);
            let mut value = eq + 1;
            while value < bytes.len() && !is_value_end(bytes[value]) {
                value += 1;
            }
            i = value;
            continue;
        }
        out.push_str(&input[i..=eq]);
        i = eq + 1;
    }
    out
}

fn is_name_byte(c: u8) -> bool {
    c.is_ascii_alphanumeric() || matches!(c, b'_' | b'.' | b'-')
}

fn is_param_boundary(c: u8) -> bool {
    matches!(
        c,
        b'?' | b'&' | b'#' | b' ' | b'\t' | b'\n' | b'\r' | b'{' | b',' | b';' | b'"' | b'\''
    )
}

fn is_value_end(c: u8) -> bool {
    matches!(c, b'&' | b'#' | b' ' | b'\t' | b'\n' | b'\r' | b'"' | b'\'')
}

fn redact_json_secrets(input: &str) -> String {
    let bytes = input.as_bytes();
    let mut out = String::with_capacity(input.len());
    let mut i = 0;
    while i < bytes.len() {
        if bytes[i] == b'"' {
            if let Some((text, next)) = read_json_string(input, i) {
                let mut colon = next;
                while colon < bytes.len() && bytes[colon].is_ascii_whitespace() {
                    colon += 1;
                }
                if colon < bytes.len() && bytes[colon] == b':' {
                    let mut value_at = colon + 1;
                    while value_at < bytes.len() && bytes[value_at].is_ascii_whitespace() {
                        value_at += 1;
                    }
                    if is_sensitive_name(&text) && value_at < bytes.len() {
                        out.push_str(&input[i..value_at]);
                        let value_end = skip_json_value(input, value_at);
                        if bytes[value_at] == b'"' {
                            out.push('"');
                            out.push_str(REDACTED);
                            out.push('"');
                        } else {
                            out.push_str(REDACTED);
                        }
                        i = value_end;
                        continue;
                    }
                }
                out.push_str(&input[i..next]);
                i = next;
                continue;
            }
        }
        let ch = input[i..].chars().next().unwrap_or('\u{FFFD}');
        out.push(ch);
        i += ch.len_utf8();
    }
    out
}

fn read_json_string(s: &str, start: usize) -> Option<(String, usize)> {
    let bytes = s.as_bytes();
    if start >= bytes.len() || bytes[start] != b'"' {
        return None;
    }
    let mut out = String::new();
    let mut i = start + 1;
    while i < bytes.len() {
        match bytes[i] {
            b'\\' => {
                if i + 1 >= bytes.len() {
                    return None;
                }
                match bytes[i + 1] {
                    b'"' => out.push('"'),
                    b'\\' => out.push('\\'),
                    b'/' => out.push('/'),
                    b'b' => out.push('\u{0008}'),
                    b'f' => out.push('\u{000c}'),
                    b'n' => out.push('\n'),
                    b'r' => out.push('\r'),
                    b't' => out.push('\t'),
                    b'u' => {
                        if i + 6 > bytes.len() {
                            return None;
                        }
                        let hex = std::str::from_utf8(&bytes[i + 2..i + 6]).ok()?;
                        let code = u32::from_str_radix(hex, 16).ok()?;
                        out.push(char::from_u32(code).unwrap_or('\u{FFFD}'));
                        i += 6;
                        continue;
                    }
                    _ => return None,
                }
                i += 2;
            }
            b'"' => return Some((out, i + 1)),
            _ => {
                let ch = s[i..].chars().next()?;
                out.push(ch);
                i += ch.len_utf8();
            }
        }
    }
    None
}

fn skip_json_value(s: &str, start: usize) -> usize {
    let bytes = s.as_bytes();
    if start >= bytes.len() {
        return start;
    }
    match bytes[start] {
        b'"' => read_json_string(s, start)
            .map(|(_, end)| end)
            .unwrap_or(s.len()),
        b'{' | b'[' => {
            let open = bytes[start];
            let close = if open == b'{' { b'}' } else { b']' };
            let mut depth = 0usize;
            let mut i = start;
            while i < bytes.len() {
                if bytes[i] == b'"' {
                    if let Some((_, end)) = read_json_string(s, i) {
                        i = end;
                        continue;
                    }
                }
                if bytes[i] == open {
                    depth += 1;
                } else if bytes[i] == close {
                    depth -= 1;
                    if depth == 0 {
                        return i + 1;
                    }
                }
                let ch = s[i..].chars().next().unwrap_or('\u{FFFD}');
                i += ch.len_utf8();
            }
            s.len()
        }
        _ => {
            let mut i = start;
            while i < bytes.len()
                && !matches!(bytes[i], b',' | b'}' | b']' | b' ' | b'\n' | b'\r' | b'\t')
            {
                i += 1;
            }
            i
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn joined(args: &[&str]) -> String {
        redact_launch_args(args).join(" ")
    }

    #[test]
    fn masks_password_flag_value_and_drops_the_secret() {
        let redacted = joined(&["--password", "secret123"]);
        assert!(redacted.contains("<redacted>"));
        assert!(!redacted.contains("secret123"));
        assert!(redacted.contains("--password"));
    }

    #[test]
    fn masks_password_equals_form() {
        let redacted = joined(&["--password=secret123"]);
        assert_eq!(redacted, "--password=<redacted>");
        assert!(!redacted.contains("secret123"));
    }

    #[test]
    fn masks_token_and_key() {
        let token = joined(&["--token", "tok-1"]);
        let key = joined(&["--key", "abc"]);
        let token_eq = joined(&["--token=tok-1"]);
        let key_eq = joined(&["--Key=abc"]);
        assert!(!token.contains("tok-1"));
        assert!(!key.contains("abc"));
        assert!(!token_eq.contains("tok-1"));
        assert!(!key_eq.contains("abc"));
        assert!(token.contains("--token"));
        assert!(key.contains("--key"));
    }

    #[test]
    fn keeps_connect_id_and_view_camera() {
        let redacted = joined(&[
            "--connect",
            "123456",
            "--password",
            "secret123",
            "--view-camera",
        ]);
        assert!(redacted.contains("123456"));
        assert!(redacted.contains("--view-camera"));
        assert!(redacted.contains("--connect"));
        assert!(!redacted.contains("secret123"));
        assert!(redacted.contains("<redacted>"));
    }

    #[test]
    fn keeps_benign_flags() {
        let args = [
            "--connect",
            "42",
            "--port-forward",
            "5900",
            "--play",
            "--file-transfer",
            "99",
        ];
        assert_eq!(
            redact_launch_args(&args),
            args.iter()
                .map(|item| (*item).to_owned())
                .collect::<Vec<_>>()
        );
    }

    #[test]
    fn masks_short_config_and_set_password_case_insensitive() {
        assert!(!joined(&["-p", "secret123"]).contains("secret123"));
        assert!(!joined(&["-P", "secret123"]).contains("secret123"));
        assert!(!joined(&["--config", "lic-secret"]).contains("lic-secret"));
        assert!(!joined(&["--set-password", "secret123"]).contains("secret123"));
        assert!(!joined(&["--PASSWORD", "secret123"]).contains("secret123"));
        assert_eq!(
            joined(&["--address_book_password", "secret123"]),
            "--address_book_password <redacted>"
        );
    }

    #[test]
    fn does_not_mask_keyboard_or_a_positional_lookalike() {
        assert_eq!(
            joined(&["--keyboard-mode", "map", "--connect", "password"]),
            "--keyboard-mode map --connect password"
        );
        assert!(!is_secret_launch_flag("--port-forward"));
        assert!(!is_secret_launch_flag("--play"));
        assert!(!is_secret_launch_flag("--file-transfer"));
        assert!(!is_secret_launch_flag("--connect"));
    }

    #[test]
    fn masks_uri_query_and_json_without_touching_the_id() {
        let uri = joined(&["komiremote://connect/123456?password=secret123&relay=true"]);
        assert!(uri.contains("123456"));
        assert!(uri.contains("relay=true"));
        assert!(!uri.contains("secret123"));
        let json = joined(&[r#"{"id":"123456","password":"secret123","connToken":"sess-9"}"#]);
        assert!(json.contains("123456"));
        assert!(!json.contains("secret123"));
        assert!(!json.contains("sess-9"));
    }
}
