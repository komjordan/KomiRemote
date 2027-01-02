/// Product and protocol versions for Komi Remote.
///
/// `VERSION` in the generated `version.rs` follows the Cargo package version
/// (what the UI, installers and file resources show). Peers still advertise
/// and compare the RustDesk protocol version below, so a product number such
/// as 2.0.0 does not change feature negotiation.

pub const UPSTREAM_VERSION: &str = "1.5.5";
pub const PROTOCOL_VERSION: &str = UPSTREAM_VERSION;
pub const KOMI_VERSION: &str = "2.0.0";
pub const KOMI_BUILD: i64 = 95;

/// Komi Remote never offers a stock RustDesk update. The flag is a real
/// function so the surrounding client code stays compiled and reviewable.
pub fn rustdesk_update_check_enabled() -> bool {
    false
}

#[cfg(test)]
mod tests {
    use super::{KOMI_BUILD, KOMI_VERSION, PROTOCOL_VERSION, UPSTREAM_VERSION};

    fn repo_root() -> std::path::PathBuf {
        let start = std::path::PathBuf::from(file!());
        let start = if start.is_absolute() {
            start
        } else {
            std::env::current_dir().expect("cwd").join(start)
        };
        let mut dir = start
            .parent()
            .expect("komi_version parent")
            .to_path_buf();
        loop {
            let cargo = dir.join("Cargo.toml");
            if let Ok(text) = std::fs::read_to_string(&cargo) {
                let head = text.lines().take(12).collect::<Vec<_>>().join("\n");
                if head.contains("name = \"rustdesk\"") {
                    return dir;
                }
            }
            if !dir.pop() {
                panic!("KomiRemote root not found from {}", file!());
            }
        }
    }

    fn read_rel(rel: &str) -> String {
        std::fs::read_to_string(repo_root().join(rel)).unwrap_or_else(|err| {
            panic!("read {rel}: {err}");
        })
    }

    fn package_version(lock: &str, name: &str) -> String {
        let mut lines = lock.lines();
        while let Some(line) = lines.next() {
            if line != "[[package]]" {
                continue;
            }
            let name_line = lines.next().unwrap_or("");
            let version_line = lines.next().unwrap_or("");
            if name_line == format!("name = \"{name}\"") {
                return version_line
                    .strip_prefix("version = \"")
                    .and_then(|rest| rest.strip_suffix('"'))
                    .unwrap_or("")
                    .to_string();
            }
        }
        panic!("package {name} missing from lock");
    }

    fn first_cargo_version(toml: &str) -> String {
        for line in toml.lines() {
            let parts: Vec<&str> = line.split('=').map(str::trim).collect();
            if parts.len() == 2 && parts[0] == "version" {
                return parts[1].trim_matches('"').to_string();
            }
        }
        panic!("no version in manifest");
    }

    #[test]
    fn komi_product_version_is_2_0_0_and_protocol_stays_1_5_5() {
        assert_eq!(KOMI_VERSION, "2.0.0");
        assert_eq!(UPSTREAM_VERSION, "1.5.5");
        assert_eq!(PROTOCOL_VERSION, "1.5.5");
        assert_ne!(PROTOCOL_VERSION, KOMI_VERSION);
        assert!(KOMI_BUILD > 93);
        assert_eq!(KOMI_BUILD, 95);
        assert!(!super::rustdesk_update_check_enabled());
        let product = first_cargo_version(&read_rel("Cargo.toml"));
        assert_eq!(product, KOMI_VERSION);
        assert_ne!(PROTOCOL_VERSION, product);
    }

    #[test]
    fn manifests_and_lockfiles_agree_on_2_0_0() {
        assert_eq!(first_cargo_version(&read_rel("Cargo.toml")), "2.0.0");
        assert_eq!(
            first_cargo_version(&read_rel("libs/portable/Cargo.toml")),
            "2.0.0"
        );
        let root_lock = read_rel("Cargo.lock");
        assert_eq!(package_version(&root_lock, "rustdesk"), "2.0.0");
        assert_eq!(
            package_version(&root_lock, "rustdesk-portable-packer"),
            "2.0.0"
        );
        let portable_lock = read_rel("libs/portable/Cargo.lock");
        assert_eq!(
            package_version(&portable_lock, "rustdesk-portable-packer"),
            "2.0.0"
        );
        let pubspec = read_rel("flutter/pubspec.yaml");
        assert!(pubspec.contains("version: 2.0.0+95"));
        let logic = read_rel("flutter/lib/desktop/komi_update_logic.dart");
        assert!(logic.contains("kKomiCurrentVersion = '2.0.0'"));
        assert!(logic.contains("kKomiCurrentBuild = 95;"));
    }

    #[test]
    fn protocol_version_is_what_peers_receive() {
        let common = read_rel("libs/hbb_common/src/lib.rs");
        assert!(common.contains("include!(\\\"komi_version.rs\\\");"));
        assert!(common.contains("cargo:rerun-if-changed=src/komi_version.rs"));
        let client = read_rel("src/client.rs");
        assert!(client.contains("version: crate::PROTOCOL_VERSION.to_owned()"));
        assert!(client.contains("version: crate::PROTOCOL_VERSION.to_string()"));
        assert!(!client.contains("version: crate::VERSION.to_owned()"));
        assert!(!client.contains("version: crate::VERSION.to_string()"));
        let mediator = read_rel("src/rendezvous_mediator.rs");
        assert_eq!(mediator.matches("version: crate::PROTOCOL_VERSION.to_owned()").count(), 3);
        assert!(!mediator.contains("version: crate::VERSION.to_owned()"));
        let connection = read_rel("src/server/connection.rs");
        assert!(connection.contains("version: PROTOCOL_VERSION.to_owned()"));
        assert!(!connection.contains("version: VERSION.to_owned()"));
        let sync = read_rel("src/hbbs_http/sync.rs");
        assert!(sync.contains("json!(crate::PROTOCOL_VERSION)"));
        assert!(sync.contains("get_version_number(crate::PROTOCOL_VERSION)"));
        assert!(!sync.contains("json!(crate::VERSION)"));
        assert!(!sync.contains("get_version_number(crate::VERSION)"));
        let display = read_rel("src/server/display_service.rs");
        assert!(display.contains("get_version_number(&crate::PROTOCOL_VERSION)"));
        assert!(!display.contains("get_version_number(&crate::VERSION)"));
    }

    #[test]
    fn about_shows_komi_2_0_and_rustdesk_1_5_5_attribution() {
        let about = read_rel("flutter/lib/desktop/pages/komi_about_page.dart");
        let logic = read_rel("flutter/lib/desktop/komi_about_logic.dart");
        assert!(logic.contains("kKomiUpstreamVersion = '1.5.5'"));
        assert!(about.contains("komiAboutEngineValue"));
        assert!(logic.contains("Basé sur RustDesk"));
        assert!(logic.contains("Purslane Tech Pte. Ltd."));
        assert!(!about.contains("line('Version : 1.5.1')"));
        assert!(!logic.contains("Fait avec cœur"));
    }

    #[test]
    fn rustdesk_update_check_is_neutralized() {
        let common = read_rel("src/common.rs");
        assert!(common.matches("if !crate::rustdesk_update_check_enabled()").count() >= 3);
        assert!(common.contains("get_version_number(crate::VERSION)"));
        let updater = read_rel("src/updater.rs");
        assert!(updater.matches("if !crate::rustdesk_update_check_enabled()").count() >= 2);
        let flutter = read_rel("flutter/lib/common.dart");
        assert!(flutter.contains("if (isKomiRemote || bind.isCustomClient())"));
        let home = read_rel("flutter/lib/desktop/pages/desktop_home_page.dart");
        assert!(home.contains("!isKomiRemote &&"));
        let mobile = read_rel("flutter/lib/mobile/pages/connection_page.dart");
        assert!(mobile.contains("isKomiRemote || bind.isCustomClient() || updateUrl.isEmpty"));
    }
}
