# EvaLauncher Documentation

This documentation set is the canonical English source for the EvaLauncher official website.

The website follows the same source/output split used by the Eva-CLI site:

- `docs/_i18n/manifest.json` registers locales, assets, and documentation paths.
- `website/_templates/` stores page templates.
- `website/_i18n/` stores localized website copy.
- `website/_blog/` stores blog metadata and post HTML fragments.
- `scripts/build-site-i18n.ps1` generates static pages.
- `scripts/validate-i18n.ps1` validates the generated structure.

The root `index.html`, `docs/index.html`, `blog/`, `zh-CN/`, and `styles.css` files are generated static output for direct hosting.
