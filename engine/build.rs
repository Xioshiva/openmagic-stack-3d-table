//! Tells the extension which commit of the rules engine it is built with.

fn main() {
    println!("cargo:rerun-if-changed=Cargo.toml");
    let all = std::fs::read_to_string("Cargo.toml").expect("Cargo.toml is beside this file");
    let core = all.lines().find(|l| l.starts_with("rules-core")).unwrap_or_default();
    let rev = core.split("rev = \"").nth(1).and_then(|r| r.split('"').next());
    println!("cargo:rustc-env=ENGINE_COMMIT={}", rev.unwrap_or_default());
}
