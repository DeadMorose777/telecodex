# Telecodex Operations

## Start

```powershell
powershell -ExecutionPolicy RemoteSigned -File D:\GitStorageG\RemoteCodex\scripts\Start-Telecodex.ps1
```

One-click alternative:

```text
D:\GitStorageG\RemoteCodex\Start-Telecodex.cmd
```

## Stop

```powershell
powershell -ExecutionPolicy RemoteSigned -File D:\GitStorageG\RemoteCodex\scripts\Stop-Telecodex.ps1
```

One-click alternative:

```text
D:\GitStorageG\RemoteCodex\Stop-Telecodex.cmd
```

## Restart

```powershell
powershell -ExecutionPolicy RemoteSigned -File D:\GitStorageG\RemoteCodex\scripts\Restart-Telecodex.ps1
```

One-click alternative:

```text
D:\GitStorageG\RemoteCodex\Restart-Telecodex.cmd
```

## Status

```powershell
powershell -ExecutionPolicy RemoteSigned -File D:\GitStorageG\RemoteCodex\scripts\Status-Telecodex.ps1
```

One-click alternative:

```text
D:\GitStorageG\RemoteCodex\Status-Telecodex.cmd
```

## Rebuild

```powershell
powershell -ExecutionPolicy RemoteSigned -File D:\GitStorageG\RemoteCodex\scripts\Build-Telecodex.ps1
```

## Change Telegram Token

1. Edit [`.env`](D:/GitStorageG/RemoteCodex/.env).
2. Replace `TELEGRAM_BOT_TOKEN=...`.
3. Restart Telecodex.

## Change Admin Whitelist

1. Edit [`telecodex.toml`](D:/GitStorageG/RemoteCodex/telecodex.toml).
2. Update `startup_admin_ids = [...]`.
3. Restart Telecodex.

## Add New Local Workspace

1. Add the absolute path to `codex.seed_workspaces` in [`telecodex.toml`](D:/GitStorageG/RemoteCodex/telecodex.toml).
2. If the workspace should always be writable by Codex when sandbox is `workspace-write`, also add its parent path to `codex.default_add_dirs`.
3. Restart Telecodex.

## Enable Forum Dashboard

Telegram-side requirements:

1. Create a `supergroup`.
2. Enable `Topics` in that group so it becomes a forum.
3. Add `@codex_ebot` to the group.
4. Promote the bot to admin with `Manage Topics`.
5. Send one message in the forum so the bot sees the chat.

Local binding:

```powershell
powershell -ExecutionPolicy Bypass -File D:\GitStorageG\RemoteCodex\scripts\Set-ForumDashboard.ps1 -ChatId <forum_chat_id>
```

If you want Telecodex to auto-create missing topics from local Codex history, use:

```powershell
powershell -ExecutionPolicy Bypass -File D:\GitStorageG\RemoteCodex\scripts\Set-ForumDashboard.ps1 -ChatId <forum_chat_id> -AutoCreateTopics
```

Then restart Telecodex.

## Logs

- stdout: [`logs/telecodex.stdout.log`](D:/GitStorageG/RemoteCodex/logs/telecodex.stdout.log)
- stderr: [`logs/telecodex.stderr.log`](D:/GitStorageG/RemoteCodex/logs/telecodex.stderr.log)

## Local Runtime Defaults

This deployment takes its defaults from the ignored local `telecodex.toml`. It currently uses `danger-full-access` and `never` approval; this permits Codex to change the selected workspace without a Telegram confirmation. Do not grant the bot to anyone outside the explicit allowlist.

`default_model` is intentionally not pinned. Existing sessions also follow the current Codex CLI default, so an obsolete model is not retained after a Codex upgrade.

## Optional Host Integrations

- External Codex completion notifications are matched by workspace (`cwd`) and sent to the corresponding forum topic. The first scan records a cursor and never backfills old Codex history.
- `TELECODEX_CONTEXT_PRESSURE_ENABLED=1` enables the upstream context-pressure hook. It is off by default because its optional helper paths are host-specific.
- `TELECODEX_LANECHECK_COMMAND` can point to a local lane-check executable. Without it, `/lane_check` reports that the command is not configured instead of trying a Linux path.

## Rollback

The pre-update source is tagged `pre-upstream-20260804`. A complete runtime backup is in `backups/pre-upstream-20260804-*` and contains the database, configuration, token file, and prior executable. Stop the service before restoring any database files.
