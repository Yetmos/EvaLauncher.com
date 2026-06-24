# Official Website Architecture

EvaLauncher.com is maintained as a static website with generated HTML output.

## Source Layers

The source layer is intentionally small:

- **Manifest:** `docs/_i18n/manifest.json` is the source of truth for locales, canonical URLs, documentation paths, and shared assets.
- **Templates:** `website/_templates/` contains HTML templates with token placeholders.
- **Locale copy:** `website/_i18n/*.json` keeps English and Chinese page copy out of HTML.
- **Blog source:** `website/_blog/posts.json` and `website/_blog/content/` define publishable posts.
- **Styles:** `website/styles.css` is the source stylesheet copied to the publish root.

## Generated Output

The build script writes the same generated pages to both `website/` and the repository root:

- `/index.html`
- `/zh-CN/index.html`
- `/docs/index.html`
- `/zh-CN/docs/index.html`
- `/blog/`
- `/zh-CN/blog/`

This keeps the repo compatible with direct root hosting while preserving a source-oriented `website/` structure.

## Validation

Validation checks that:

- enabled locales have locale JSON files,
- registered docs and assets exist,
- generated pages have no unresolved template tokens,
- canonical and alternate links are present,
- blog categories and posts produce static pages.
