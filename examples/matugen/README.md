# matugen → grimshell

grimshell themes are JSON files keyed by Material 3 colour roles, which are
the same names matugen generates. These two templates turn a wallpaper into a
dark and a light theme.

1. Copy the templates somewhere stable, e.g. `~/.config/matugen/templates/`.
2. Add to `~/.config/matugen/config.toml`:

```toml
[templates.grimshell-dark]
input_path = "~/.config/matugen/templates/grimshell-dark.json"
output_path = "~/.config/grimshell/themes/matugen-dark.json"

[templates.grimshell-light]
input_path = "~/.config/matugen/templates/grimshell-light.json"
output_path = "~/.config/grimshell/themes/matugen-light.json"
```

3. In `settings.lua`:

```lua
theme = { palette = "matugen-dark", light_palette = "matugen-light" }
```

Running `matugen image <wallpaper>` rewrites the files and the shell restyles
live. Roles matugen doesn't produce (warning, success, info, muted text) fall
back to tertiary/secondary/primary/outline; add them to the template by hand
if you want specific colours.
