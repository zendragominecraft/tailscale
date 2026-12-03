# ⚡ ZenXCloud Master Fix

**One-click SSH & Tailscale setup for Ubuntu/Debian VPS and LXC containers.**

ZenXCloud Master Fix is a Bash installer designed to simplify VPS setup by configuring SSH access, installing Tailscale, and automatically handling environments where `/dev/net/tun` is unavailable.

## ✨ Features

- Installs and configures OpenSSH Server.
- Enables root password authentication.
- Allows you to set your root password during setup.
- Installs Tailscale automatically.
- Detects whether TUN networking is available.
- Automatically uses Tailscale userspace networking when required.
- Supports Ubuntu and Debian-based systems.
- Displays your SSH and Tailscale connection information.

## 🚀 Installation

Run this command on your VPS:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/zendragominecraft/tailscale/main/zenxcloud-master-fix.sh)
```

Follow the on-screen instructions.

## 📋 Requirements

- Ubuntu or Debian-based VPS/LXC.
- Root access.
- Internet connection.
- A valid Tailscale authentication key.

## 🔐 Security Notice

- Use a strong, unique root password.
- Never share your root password or Tailscale authentication key.
- Root password SSH login can increase security risks.
- For better security, consider SSH key authentication and restrict SSH access to trusted networks.

## 🖥️ After Installation

Check your Tailscale IP:

```bash
tailscale ip -4
```

Check your Tailscale status:

```bash
tailscale status
```

Check SSH service:

```bash
systemctl status ssh
```

## 🛠️ Troubleshooting

If SSH is not working:

```bash
systemctl restart ssh
systemctl status ssh
```

If Tailscale is not working:

```bash
systemctl status tailscaled
```

For userspace networking, check:

```bash
systemctl status tailscaled-userspace
```

## 👨‍💻 Developer

**ZenXCloud**

GitHub: [@zendragominecraft](https://github.com/zendragominecraft)

Repository: [tailscale](https://github.com/zendragominecraft/tailscale)

---

<p align="center">
  **Powered by ZenXCloud**
  <br>
  Simplifying VPS management, one command at a time.
</p>
