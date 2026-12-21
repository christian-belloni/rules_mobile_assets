load("@rules_rs//rs:rust_binary.bzl", "rust_binary")
load("@rules_rs//rs:rust_test.bzl", "rust_test")
load("@resizer_crates//resizer:data.bzl", "all_crate_deps")

exports_files([
    "Cargo.lock",
    "Cargo.toml",
])

rust_binary(
    name = "resizer",
    srcs = ["src/main.rs"],
    crate_name = "resizer",
    edition = "2024",
    visibility = ["//visibility:public"],
    deps = all_crate_deps(),
)

rust_test(
    name = "resizer_test",
    srcs = ["src/main.rs"],
    crate_name = "resizer",
    edition = "2024",
    deps = all_crate_deps(),
)
