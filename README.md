# EvaLauncher.com

Official static website for EvaLauncher.

The site now follows the same source/output shape used by the Eva-CLI website: source templates and locale data generate publishable static pages.

## Structure

- `docs/_i18n/manifest.json` registers locales, assets, and documentation paths.
- `website/_templates/` stores reusable HTML templates.
- `website/_i18n/` stores localized website copy.
- `website/_blog/` stores blog metadata and post HTML fragments.
- `scripts/build-site-i18n.ps1` generates static pages.
- `scripts/validate-i18n.ps1` validates generated pages and source mappings.
- `index.html`, `docs/`, `blog/`, `zh-CN/`, and `styles.css` are generated publishable output.

## Local Build

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\build-site-i18n.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\validate-i18n.ps1
```

The generated output is static HTML/CSS and can be served from the repository root or from a Pages artifact.
