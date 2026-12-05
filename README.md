# Claude Code config

My portable Claude Code settings. Only files I write myself are tracked.
`.gitignore` ignores everything Claude Code generates (state, caches,
credentials, synced copies).

On a new machine, clone this repo to `~/.claude-code`, then run
`./install-deps.sh` to install the status line's dependencies (`jq`).

## Carrying plugins between machines

Don't commit `plugins/`. It holds installed copies, caches and absolute
paths that only work on the machine that wrote them. Declare plugins in
`settings.json` instead, and Claude Code installs them on first run:

```json
{
  "extraKnownMarketplaces": {
    "my-marketplace": {
      "source": { "source": "github", "repo": "owner/repo" }
    }
  },
  "enabledPlugins": {
    "plugin-name@my-marketplace": true
  }
}
```

- `extraKnownMarketplaces` lists the marketplaces to add. You don't need
  this for the official one (`claude-plugins-official`).
- `enabledPlugins` lists the plugins to turn on, as `<plugin>@<marketplace>`.

Running `/plugin install` writes the plugin into `enabledPlugins` for you.
Commit `settings.json` afterwards.

Plugins and skills that come from your claude.ai account (`plugins/synced/`,
`skills/synced/`) sync again when you sign in, so you don't need to declare
them.
