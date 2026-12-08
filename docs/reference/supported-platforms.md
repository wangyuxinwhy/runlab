---
title: Supported Platforms
description: Native Linux release profiles and prerequisites.
---

# Supported Platforms

RunLab supports Linux only:

- Linux x86-64 (`x86_64-unknown-linux-gnu`) through `NativeEngine` and `runc`.
- Linux ARM64 (`aarch64-unknown-linux-gnu`) through `NativeEngine` and `runc`.

macOS and Windows are not supported. RunLab does not ship or manage a local Linux VM.

The release profile fixes the Rust toolchain, MSRV, `runc` version (1.5.1), unified cgroup v2, OverlayFS, and expected Linux prerequisites (`ip`, `iptables`, `ip6tables`, `nsenter`, and `net.ipv4.ip_forward=1` for egress). A platform claim is made only after the release artifact itself passes its native installation and execution gate.
