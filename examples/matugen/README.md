# matugen → qs-desktop

qs-desktop themes are JSON files keyed by Material 3 colour roles, which are
the same names matugen generates. These two templates turn a wallpaper into a
dark and a light theme.

1. Copy the templates somewhere stable, e.g. `~/.config/matugen/templates/`.
2. Add to `~/.config/matugen/config.toml`:

```toml
[templates.qs-desktop-dark]
input_path = "~/.config/matugen/templates/qs-desktop-dark.json"
output_path = "~/.config/qs-desktop/themes/matugen-dark.json"

[templates.qs-desktop-light]
input_path = "~/.config/matugen/templates/qs-desktop-light.json"
output_path = "~/.config/qs-desktop/themes/matugen-light.json"
```

3. In `settings.lua`:

```lua
theme = { palette = "matugen-dark", light_palette = "matugen-light" }
```

Running `matugen image <wallpaper>` rewrites the files and the shell restyles
live. Roles matugen doesn't produce (warning, success, info, muted text) fall
back to tertiary/secondary/primary/outline; add them to the template by hand
if you want specific colours.
