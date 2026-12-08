---
title: Install RunLab
description: Install RunLab on Linux x86-64 or ARM64.
---

# Install RunLab

RunLab is a Linux-only runtime that executes OCI workloads directly through `NativeEngine` and `runc`.

## Linux

Install the prebuilt GitHub Release with the verified installer, or build from crates.io:

```bash
curl --proto '=https' --tlsv1.2 -fsSL \
  https://github.com/wangyuxinwhy/runlab/releases/latest/download/install.sh \
  -o install-runlab.sh
sh install-runlab.sh

cargo install runlab --version 0.2.1 --locked
```

The GitHub Release installer verifies the selected archive SHA-256 before publishing files and includes the verified runc 1.5.1 binary as `runlab-runc`. RunLab prefers this private sibling executable, so a complete Release installation neither replaces nor depends on an unrelated system `runc`. Cargo installation requires Rust 1.95 or newer and uses `runc` from `PATH`; RunLab requires that runtime to report exact OCI Runtime Specification 1.3.0 support and expose `runc create --pidfd-socket`. The tested runtime is runc 1.5.1.

Native execution uses the rootful Linux reference profile. It requires the unified cgroup v2 hierarchy mounted at `/sys/fs/cgroup` and OverlayFS; cgroup v1 and hybrid layouts are unsupported. Egress mode additionally requires the `ip`, `iptables`, `ip6tables`, and `nsenter` executables plus `net.ipv4.ip_forward=1`. On Debian and Ubuntu the executables are normally provided by:

```bash
apt-get install iproute2 iptables util-linux
sysctl net.ipv4.ip_forward
```

The second command only inspects forwarding. RunLab and its installer do not install host packages, enable forwarding, or change firewall policy.

## Verify the installation

```bash
runlab --version
runlab --help
runlab docs get start-here
```

The command, bundled documentation, and public schema are version-matched. Do not substitute interface names remembered from another release.
