# Herdr Always Sound

Hear when an agent finishes, even while you're looking at its tab. A different sound plays when the agent needs input. This is an independent **Windows** plugin, tested with [Herdr](https://github.com/herdrdev/herdr) 0.9.5 in Alacritty.

## Install

Run this in a terminal connected to Herdr and review the install prompt:

```powershell
herdr plugin install Dyu-36/herdr-always-sound
```

**Avoid double sounds:** the plugin handles both foreground and background agents. Set the following in `%APPDATA%\herdr\config.toml`, editing the existing section if present:

```toml
[ui.sound]
enabled = false
```

```powershell
herdr config check
herdr server reload-config
```

This leaves popups alone but mutes **all** built-in Herdr sounds, including manual `herdr notification show --sound done` calls. The plugin uses its own two MP3s, not Herdr's per-agent or custom sound settings. It respects `HERDR_DISABLE_SOUND`.

## Verify

Give an agent a short task and stay on its tab. Repeat with a different tab selected. Check for one `played done` line per completed turn:

```powershell
herdr plugin log list --plugin local.always-sound --limit 10
```

If you see a script execution error, check whether your Windows policy allows local PowerShell scripts. The plugin does not change your execution policy.

## How it works

Herdr runs `notify.ps1` on `pane.agent_status_changed`. A finished agent can appear as `idle` on the active tab and `done` in the background. The hook checks `completion_seq` from `herdr agent get` to distinguish a completed turn from an agent that just started. A current `blocked` state plays the request sound instead.

A per-terminal lock and a small marker in Herdr's plugin state directory suppress duplicate events. The hook plays audio on the Windows machine running the Herdr server, using Windows PowerShell and WPF. It does not poll, read terminal output, or run a separate background service.

## Update or remove

```powershell
herdr plugin update local.always-sound
```

To remove it, run `herdr plugin uninstall local.always-sound`, restore your previous `[ui.sound]` setting, and run `herdr server reload-config`.

## License

[Apache-2.0](LICENSE). The [two original sounds](https://github.com/herdrdev/herdr/tree/v0.9.5/assets/sounds) are unchanged from Herdr v0.9.5. The Windows player is adapted from [Herdr's playback code](https://github.com/herdrdev/herdr/blob/v0.9.5/src/sound.rs).
