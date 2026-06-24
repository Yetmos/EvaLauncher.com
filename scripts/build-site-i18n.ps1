#!/usr/bin/env pwsh
Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$Root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$ManifestPath = Join-Path $Root "docs/_i18n/manifest.json"
$TemplateRoot = Join-Path $Root "website/_templates"
$LocaleRoot = Join-Path $Root "website/_i18n"
$WebsiteRoot = Join-Path $Root "website"
$BlogDataPath = Join-Path $Root "website/_blog/posts.json"

function Read-JsonFile {
  param([Parameter(Mandatory = $true)][string]$Path)
  return Get-Content -Raw -Encoding UTF8 -LiteralPath $Path | ConvertFrom-Json
}

function Write-Utf8NoBom {
  param(
    [Parameter(Mandatory = $true)][string]$Path,
    [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Content
  )

  $directory = Split-Path -Parent $Path
  if ($directory) {
    New-Item -ItemType Directory -Force -Path $directory | Out-Null
  }

  $encoding = New-Object System.Text.UTF8Encoding($false)
  [System.IO.File]::WriteAllText($Path, $Content, $encoding)
}

function Html {
  param([AllowNull()][string]$Value)
  if ($null -eq $Value) {
    return ""
  }

  return [System.Net.WebUtility]::HtmlEncode($Value)
}

function Apply-Template {
  param(
    [Parameter(Mandatory = $true)][string]$Template,
    [Parameter(Mandatory = $true)][hashtable]$Tokens
  )

  $output = $Template
  foreach ($key in $Tokens.Keys) {
    $output = $output.Replace("{{$key}}", [string]$Tokens[$key])
  }

  if ($output -match "{{[^}]+}}") {
    throw "Template still contains an unresolved token: $($Matches[0])"
  }

  return $output
}

function Get-PropertyValue {
  param(
    [Parameter(Mandatory = $true)]$Object,
    [Parameter(Mandatory = $true)][string]$Name
  )

  $property = $Object.PSObject.Properties | Where-Object { $_.Name -eq $Name } | Select-Object -First 1
  if ($null -eq $property) {
    return $null
  }

  return $property.Value
}

function Get-Document {
  param(
    [Parameter(Mandatory = $true)]$Manifest,
    [Parameter(Mandatory = $true)][string]$Id
  )

  $document = @($Manifest.documents | Where-Object { $_.id -eq $Id }) | Select-Object -First 1
  if ($null -eq $document) {
    throw "Document '$Id' is not registered in docs/_i18n/manifest.json."
  }

  return $document
}

function Get-DocumentPath {
  param(
    [Parameter(Mandatory = $true)]$Manifest,
    [Parameter(Mandatory = $true)][string]$DocumentId,
    [Parameter(Mandatory = $true)][string]$LocaleCode
  )

  $document = Get-Document -Manifest $Manifest -Id $DocumentId
  if ($LocaleCode -eq $Manifest.defaultLocale) {
    return [string]$document.source
  }

  $translation = Get-PropertyValue -Object $document.translations -Name $LocaleCode
  if ([string]::IsNullOrWhiteSpace($translation)) {
    return [string]$document.source
  }

  return [string]$translation
}

function Join-SiteUrl {
  param(
    [Parameter(Mandatory = $true)][string]$BaseUrl,
    [Parameter(Mandatory = $true)][string]$Path
  )

  $base = $BaseUrl.TrimEnd("/")
  if ($Path.StartsWith("/")) {
    return "$base$Path"
  }

  return "$base/$Path"
}

function Get-LocaleHomePath {
  param(
    [Parameter(Mandatory = $true)]$Manifest,
    [Parameter(Mandatory = $true)][string]$LocaleCode
  )

  if ($LocaleCode -eq $Manifest.defaultLocale) {
    return "/"
  }

  return "/$LocaleCode/"
}

function Get-DocsIndexPath {
  param(
    [Parameter(Mandatory = $true)]$Manifest,
    [Parameter(Mandatory = $true)][string]$LocaleCode
  )

  if ($LocaleCode -eq $Manifest.defaultLocale) {
    return "/docs/"
  }

  return "/$LocaleCode/docs/"
}

function Get-BlogIndexPath {
  param(
    [Parameter(Mandatory = $true)]$Manifest,
    [Parameter(Mandatory = $true)][string]$LocaleCode
  )

  if ($LocaleCode -eq $Manifest.defaultLocale) {
    return "/blog/"
  }

  return "/$LocaleCode/blog/"
}

function Get-BlogCategoryPath {
  param(
    [Parameter(Mandatory = $true)]$Manifest,
    [Parameter(Mandatory = $true)][string]$LocaleCode,
    [Parameter(Mandatory = $true)][string]$CategoryId
  )

  return "$(Get-BlogIndexPath -Manifest $Manifest -LocaleCode $LocaleCode)category/$CategoryId/"
}

function Get-BlogPostPath {
  param(
    [Parameter(Mandatory = $true)]$Manifest,
    [Parameter(Mandatory = $true)][string]$LocaleCode,
    [Parameter(Mandatory = $true)][string]$Slug
  )

  return "$(Get-BlogIndexPath -Manifest $Manifest -LocaleCode $LocaleCode)$Slug/"
}

function Convert-RootRelativeHref {
  param(
    [Parameter(Mandatory = $true)][string]$FromSitePath,
    [Parameter(Mandatory = $true)][string]$TargetSitePath
  )

  if ($FromSitePath -eq $TargetSitePath) {
    return "./"
  }

  $from = $FromSitePath.Trim("/")
  $target = $TargetSitePath.TrimStart("/")
  $depth = if ([string]::IsNullOrWhiteSpace($from)) {
    0
  } else {
    @($from.Split("/") | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }).Count
  }

  $prefix = if ($depth -eq 0) {
    ""
  } else {
    ("../" * $depth)
  }

  if ([string]::IsNullOrWhiteSpace($target)) {
    return $(if ($prefix) { $prefix } else { "./" })
  }

  return "$prefix$target"
}

function Get-OutputPath {
  param([Parameter(Mandatory = $true)][string]$SitePath)

  if ($SitePath -eq "/") {
    return Join-Path $Root "index.html"
  }

  return Join-Path (Join-Path $Root ($SitePath.Trim("/") -replace "/", [System.IO.Path]::DirectorySeparatorChar)) "index.html"
}

function Get-WebsiteOutputPath {
  param([Parameter(Mandatory = $true)][string]$SitePath)

  if ($SitePath -eq "/") {
    return Join-Path $WebsiteRoot "index.html"
  }

  return Join-Path (Join-Path $WebsiteRoot ($SitePath.Trim("/") -replace "/", [System.IO.Path]::DirectorySeparatorChar)) "index.html"
}

function Write-GeneratedPage {
  param(
    [Parameter(Mandatory = $true)][string]$SitePath,
    [Parameter(Mandatory = $true)][string]$Content
  )

  Write-Utf8NoBom -Path (Get-OutputPath -SitePath $SitePath) -Content $Content
  Write-Utf8NoBom -Path (Get-WebsiteOutputPath -SitePath $SitePath) -Content $Content
}

function New-AlternateLinks {
  param(
    [Parameter(Mandatory = $true)]$Manifest,
    [Parameter(Mandatory = $true)]$Locales,
    [Parameter(Mandatory = $true)][ValidateSet("home", "docs", "blog-index", "blog-category", "blog-post")][string]$PageKind,
    [string]$CategoryId,
    $Post,
    $Posts
  )

  $links = New-Object System.Collections.Generic.List[string]
  foreach ($locale in $Locales) {
    $code = [string]$locale.code
    if ($PageKind -eq "home") {
      $path = Get-LocaleHomePath -Manifest $Manifest -LocaleCode $code
    } elseif ($PageKind -eq "docs") {
      $path = Get-DocsIndexPath -Manifest $Manifest -LocaleCode $code
    } elseif ($PageKind -eq "blog-index") {
      $path = Get-BlogIndexPath -Manifest $Manifest -LocaleCode $code
    } elseif ($PageKind -eq "blog-category") {
      $path = Get-BlogCategoryPath -Manifest $Manifest -LocaleCode $code -CategoryId $CategoryId
    } else {
      $localizedPost = @($Posts | Where-Object { $_.id -eq $Post.id -and $_.locale -eq $code }) | Select-Object -First 1
      if ($null -eq $localizedPost) {
        continue
      }
      $path = Get-BlogPostPath -Manifest $Manifest -LocaleCode $code -Slug ([string]$localizedPost.slug)
    }

    $href = Html (Join-SiteUrl -BaseUrl $Manifest.siteUrl -Path $path)
    $links.Add("    <link rel=`"alternate`" hreflang=`"$(Html $code)`" href=`"$href`">")
  }

  $defaultPath = if ($PageKind -eq "home") {
    Get-LocaleHomePath -Manifest $Manifest -LocaleCode ([string]$Manifest.defaultLocale)
  } elseif ($PageKind -eq "docs") {
    Get-DocsIndexPath -Manifest $Manifest -LocaleCode ([string]$Manifest.defaultLocale)
  } elseif ($PageKind -eq "blog-index") {
    Get-BlogIndexPath -Manifest $Manifest -LocaleCode ([string]$Manifest.defaultLocale)
  } elseif ($PageKind -eq "blog-category") {
    Get-BlogCategoryPath -Manifest $Manifest -LocaleCode ([string]$Manifest.defaultLocale) -CategoryId $CategoryId
  } else {
    $defaultPost = @($Posts | Where-Object { $_.id -eq $Post.id -and $_.locale -eq $Manifest.defaultLocale }) | Select-Object -First 1
    if ($null -eq $defaultPost) {
      Get-BlogPostPath -Manifest $Manifest -LocaleCode ([string]$Post.locale) -Slug ([string]$Post.slug)
    } else {
      Get-BlogPostPath -Manifest $Manifest -LocaleCode ([string]$Manifest.defaultLocale) -Slug ([string]$defaultPost.slug)
    }
  }

  $links.Add("    <link rel=`"alternate`" hreflang=`"x-default`" href=`"$(Html (Join-SiteUrl -BaseUrl $Manifest.siteUrl -Path $defaultPath))`">")
  return ($links -join "`n")
}

function New-LanguageSwitch {
  param(
    [Parameter(Mandatory = $true)]$Locales,
    [Parameter(Mandatory = $true)][hashtable]$HrefByLocale,
    [Parameter(Mandatory = $true)][string]$CurrentLocale
  )

  $items = New-Object System.Collections.Generic.List[string]
  foreach ($locale in $Locales) {
    $code = [string]$locale.code
    $current = if ($code -eq $CurrentLocale) { " aria-current=`"page`"" } else { "" }
    $items.Add("          <a href=`"$(Html $HrefByLocale[$code])`"$current>$(Html $locale.nativeLabel)</a>")
  }

  return @"
      <div class="language-switch" aria-label="Language switch">
        <span>Language</span>
        <div class="language-links">
$($items -join "`n")
        </div>
      </div>
"@
}

function New-NavLinks {
  param(
    [Parameter(Mandatory = $true)]$LocaleData,
    [Parameter(Mandatory = $true)][string]$HomeHref,
    [Parameter(Mandatory = $true)][string]$DocsHref,
    [Parameter(Mandatory = $true)][string]$BlogHref,
    [Parameter(Mandatory = $true)][string]$DiscussionHref,
    [Parameter(Mandatory = $true)][string]$FeedbackHref,
    [Parameter(Mandatory = $true)][string]$GitHubHref,
    [Parameter(Mandatory = $true)][string]$PrivacyHref
  )

  return @"
        <a href="$(Html $HomeHref)">$(Html $LocaleData.nav.home)</a>
        <a href="$(Html $DocsHref)">$(Html $LocaleData.nav.docs)</a>
        <a href="$(Html $BlogHref)">$(Html $LocaleData.nav.blog)</a>
        <a href="$(Html $DiscussionHref)">$(Html $LocaleData.nav.discussion)</a>
        <a href="$(Html $FeedbackHref)">$(Html $LocaleData.nav.feedback)</a>
        <a href="$(Html $GitHubHref)">$(Html $LocaleData.nav.github)</a>
        <a href="$(Html $PrivacyHref)" target="_blank" rel="noreferrer">$(Html $LocaleData.nav.privacy)</a>
"@
}

function New-HeroHighlights {
  param([Parameter(Mandatory = $true)]$Highlights)

  $items = New-Object System.Collections.Generic.List[string]
  foreach ($item in $Highlights) {
    $items.Add("            <span>$(Html $item)</span>")
  }

  return ($items -join "`n")
}

function New-Steps {
  param([Parameter(Mandatory = $true)]$Steps)

  $items = New-Object System.Collections.Generic.List[string]
  foreach ($step in $Steps) {
    $items.Add("            <li><b>$(Html $step.label)</b><span>$(Html $step.description)</span></li>")
  }

  return ($items -join "`n")
}

function New-StatusItems {
  param([Parameter(Mandatory = $true)]$Items)

  $output = New-Object System.Collections.Generic.List[string]
  foreach ($item in $Items) {
    $output.Add("          <article class=`"status-card`"><span>$(Html $item.title)</span><small>$(Html $item.body)</small></article>")
  }

  return ($output -join "`n")
}

function New-FeedbackOptions {
  param([Parameter(Mandatory = $true)]$Options)

  $items = New-Object System.Collections.Generic.List[string]
  foreach ($option in $Options) {
    $items.Add("                <option value=`"$(Html $option)`">$(Html $option)</option>")
  }

  return ($items -join "`n")
}

function New-GitHubCards {
  param([Parameter(Mandatory = $true)]$Cards)

  $items = New-Object System.Collections.Generic.List[string]
  foreach ($card in $Cards) {
    $items.Add(@"
          <article class="github-card">
            <span>$(Html $card.title)</span>
            <small>$(Html $card.body)</small>
            <a class="secondary-action" href="$(Html $card.url)" target="_blank" rel="noreferrer">$(Html $card.action)</a>
          </article>
"@)
  }

  return ($items -join "`n")
}

function New-HomeDocCards {
  param(
    [Parameter(Mandatory = $true)]$Manifest,
    [Parameter(Mandatory = $true)]$Cards,
    [Parameter(Mandatory = $true)][string]$LocaleCode,
    [Parameter(Mandatory = $true)][string]$FromSitePath
  )

  $items = New-Object System.Collections.Generic.List[string]
  foreach ($card in $Cards) {
    $docPath = Get-DocumentPath -Manifest $Manifest -DocumentId ([string]$card.id) -LocaleCode $LocaleCode
    $href = Convert-RootRelativeHref -FromSitePath $FromSitePath -TargetSitePath "/$docPath"
    $items.Add("          <a class=`"doc-link`" href=`"$(Html $href)`"><span>$(Html $card.title)</span><small>$(Html $card.description)</small></a>")
  }

  return ($items -join "`n")
}

function New-LanguageList {
  param(
    [Parameter(Mandatory = $true)]$Manifest,
    [Parameter(Mandatory = $true)]$Locales,
    [Parameter(Mandatory = $true)][string]$FromSitePath
  )

  $items = New-Object System.Collections.Generic.List[string]
  foreach ($locale in $Locales) {
    $code = [string]$locale.code
    $href = Convert-RootRelativeHref -FromSitePath $FromSitePath -TargetSitePath (Get-DocsIndexPath -Manifest $Manifest -LocaleCode $code)
    $items.Add("            <a class=`"language-option`" href=`"$(Html $href)`"><strong>$(Html $locale.nativeLabel)</strong><span>$(Html $locale.coverage)</span></a>")
  }

  return ($items -join "`n")
}

function New-DocumentLinks {
  param(
    [Parameter(Mandatory = $true)]$Manifest,
    [Parameter(Mandatory = $true)]$Documents,
    [Parameter(Mandatory = $true)]$Locales,
    [Parameter(Mandatory = $true)][string]$LocaleCode,
    [Parameter(Mandatory = $true)][string]$FromSitePath
  )

  $items = New-Object System.Collections.Generic.List[string]
  foreach ($document in $Documents) {
    $actions = New-Object System.Collections.Generic.List[string]
    foreach ($locale in $Locales) {
      $code = [string]$locale.code
      $docPath = Get-DocumentPath -Manifest $Manifest -DocumentId ([string]$document.id) -LocaleCode $code
      $href = Convert-RootRelativeHref -FromSitePath $FromSitePath -TargetSitePath "/$docPath"
      $actions.Add("              <a href=`"$(Html $href)`">$(Html $locale.nativeLabel)</a>")
    }

    $items.Add(@"
          <article class="doc-row">
            <div>
              <h3>$(Html $document.title)</h3>
              <p>$(Html $document.description)</p>
            </div>
            <div class="doc-row-actions">
$($actions -join "`n")
            </div>
          </article>
"@)
  }

  return ($items -join "`n")
}

function Get-CategoryLabel {
  param(
    [Parameter(Mandatory = $true)]$Category,
    [Parameter(Mandatory = $true)][string]$LocaleCode
  )

  $label = Get-PropertyValue -Object $Category.labels -Name $LocaleCode
  if ([string]::IsNullOrWhiteSpace($label)) {
    return [string]$Category.id
  }

  return [string]$label
}

function New-BlogCategoryLinks {
  param(
    [Parameter(Mandatory = $true)]$Manifest,
    [Parameter(Mandatory = $true)]$Categories,
    [Parameter(Mandatory = $true)]$Posts,
    [Parameter(Mandatory = $true)][string]$LocaleCode,
    [Parameter(Mandatory = $true)][string]$FromSitePath
  )

  $items = New-Object System.Collections.Generic.List[string]
  foreach ($category in $Categories) {
    $categoryId = [string]$category.id
    $label = Get-CategoryLabel -Category $category -LocaleCode $LocaleCode
    $count = @($Posts | Where-Object { $_.locale -eq $LocaleCode -and $_.category -eq $categoryId }).Count
    $href = Convert-RootRelativeHref -FromSitePath $FromSitePath -TargetSitePath (Get-BlogCategoryPath -Manifest $Manifest -LocaleCode $LocaleCode -CategoryId $categoryId)
    $items.Add("            <a href=`"$(Html $href)`">$(Html $label)<span>$(Html ([string]$count))</span></a>")
  }

  return ($items -join "`n")
}

function New-BlogPostCards {
  param(
    [Parameter(Mandatory = $true)]$Manifest,
    [Parameter(Mandatory = $true)]$Posts,
    [Parameter(Mandatory = $true)]$Categories,
    [Parameter(Mandatory = $true)]$LocaleData,
    [Parameter(Mandatory = $true)][string]$LocaleCode,
    [Parameter(Mandatory = $true)][string]$FromSitePath
  )

  $items = New-Object System.Collections.Generic.List[string]
  $sortedPosts = @($Posts | Sort-Object -Property @{ Expression = { [datetime]$_.date }; Descending = $true }, @{ Expression = { [string]$_.title }; Ascending = $true })
  foreach ($post in $sortedPosts) {
    $category = @($Categories | Where-Object { $_.id -eq $post.category }) | Select-Object -First 1
    $categoryLabel = Get-CategoryLabel -Category $category -LocaleCode $LocaleCode
    $postHref = Convert-RootRelativeHref -FromSitePath $FromSitePath -TargetSitePath (Get-BlogPostPath -Manifest $Manifest -LocaleCode $LocaleCode -Slug ([string]$post.slug))
    $categoryHref = Convert-RootRelativeHref -FromSitePath $FromSitePath -TargetSitePath (Get-BlogCategoryPath -Manifest $Manifest -LocaleCode $LocaleCode -CategoryId ([string]$post.category))
    $items.Add(@"
            <article class="blog-card">
              <div class="blog-meta">
                <span>$(Html $LocaleData.blog.dateLabel) <time datetime="$(Html $post.date)">$(Html $post.date)</time></span>
                <a href="$(Html $categoryHref)">$(Html $LocaleData.blog.categoryLabel) $(Html $categoryLabel)</a>
              </div>
              <h3><a href="$(Html $postHref)">$(Html $post.title)</a></h3>
              <p>$(Html $post.description)</p>
              <a class="blog-card-link" href="$(Html $postHref)">$(Html $LocaleData.blog.readMore)</a>
            </article>
"@)
  }

  if ($items.Count -eq 0) {
    return "            <p class=`"blog-empty`">$(Html $LocaleData.blog.emptyState)</p>"
  }

  return ($items -join "`n")
}

$manifest = Read-JsonFile -Path $ManifestPath
$locales = @($manifest.locales | Where-Object { $_.enabled -ne $false })
$blogData = Read-JsonFile -Path $BlogDataPath
$blogCategories = @($blogData.categories)
$blogPosts = @($blogData.posts)

$homeTemplate = Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $TemplateRoot "home.html")
$docsTemplate = Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $TemplateRoot "docs-index.html")
$blogIndexTemplate = Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $TemplateRoot "blog-index.html")
$blogCategoryTemplate = Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $TemplateRoot "blog-category.html")
$blogPostTemplate = Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $TemplateRoot "blog-post.html")

foreach ($locale in $locales) {
  $localeCode = [string]$locale.code
  $localeData = Read-JsonFile -Path (Join-Path $LocaleRoot "$localeCode.json")
  $homePath = Get-LocaleHomePath -Manifest $manifest -LocaleCode $localeCode
  $docsPath = Get-DocsIndexPath -Manifest $manifest -LocaleCode $localeCode
  $blogPath = Get-BlogIndexPath -Manifest $manifest -LocaleCode $localeCode
  $assetPrefix = Convert-RootRelativeHref -FromSitePath $homePath -TargetSitePath "/"

  $homeHrefByLocale = @{}
  foreach ($targetLocale in $locales) {
    $homeHrefByLocale[[string]$targetLocale.code] = Convert-RootRelativeHref -FromSitePath $homePath -TargetSitePath (Get-LocaleHomePath -Manifest $manifest -LocaleCode ([string]$targetLocale.code))
  }

  $homeTokens = @{
    lang = Html $localeCode
    dir = Html $locale.dir
    title = Html $localeData.meta.title
    description = Html $localeData.meta.description
    canonicalUrl = Html (Join-SiteUrl -BaseUrl $manifest.siteUrl -Path $homePath)
    alternateLinks = New-AlternateLinks -Manifest $manifest -Locales $locales -PageKind "home"
    assetPrefix = Html $assetPrefix
    homeUrl = Html "./"
    brandTagline = Html $localeData.brand.tagline
    navLabel = Html $localeData.nav.label
    navLinks = New-NavLinks -LocaleData $localeData -HomeHref "./" -DocsHref (Convert-RootRelativeHref -FromSitePath $homePath -TargetSitePath $docsPath) -BlogHref (Convert-RootRelativeHref -FromSitePath $homePath -TargetSitePath $blogPath) -DiscussionHref "#discussion" -FeedbackHref "#feedback" -GitHubHref "#github" -PrivacyHref $localeData.privacyUrl
    languageSwitch = New-LanguageSwitch -Locales $locales -HrefByLocale $homeHrefByLocale -CurrentLocale $localeCode
    heroEyebrow = Html $localeData.home.heroEyebrow
    heroTitle = Html $localeData.home.heroTitle
    heroTagline = Html $localeData.home.heroTagline
    heroLead = Html $localeData.home.heroLead
    highlightsLabel = Html $localeData.home.highlightsLabel
    heroHighlights = New-HeroHighlights -Highlights $localeData.home.heroHighlights
    structurePanelLabel = Html $localeData.home.structurePanelLabel
    structurePanelKicker = Html $localeData.home.structurePanelKicker
    structurePanelTitle = Html $localeData.home.structurePanelTitle
    structureSteps = New-Steps -Steps $localeData.home.structureSteps
    structurePanelNote = Html $localeData.home.structurePanelNote
    actionsLabel = Html $localeData.home.actionsLabel
    heroActions = @"
            <a class="primary-action" href="$(Html (Convert-RootRelativeHref -FromSitePath $homePath -TargetSitePath $docsPath))">$(Html $localeData.home.primaryAction)</a>
            <a class="secondary-action" href="$(Html (Convert-RootRelativeHref -FromSitePath $homePath -TargetSitePath $blogPath))">$(Html $localeData.home.secondaryAction)</a>
"@
    docsEyebrow = Html $localeData.home.docsEyebrow
    docsTitle = Html $localeData.home.docsTitle
    docCards = New-HomeDocCards -Manifest $manifest -Cards $localeData.home.docCards -LocaleCode $localeCode -FromSitePath $homePath
    statusEyebrow = Html $localeData.home.statusEyebrow
    statusTitle = Html $localeData.home.statusTitle
    statusItems = New-StatusItems -Items $localeData.home.statusItems
    discussionEyebrow = Html $localeData.home.discussionEyebrow
    discussionTitle = Html $localeData.home.discussionTitle
    discussionBody = Html $localeData.home.discussionBody
    discussionPanelTitle = Html $localeData.home.discussionPanelTitle
    discussionPanelBody = Html $localeData.home.discussionPanelBody
    discussionAction = Html $localeData.home.discussionAction
    discussionUrl = Html $localeData.discussionUrl
    feedbackEyebrow = Html $localeData.home.feedbackEyebrow
    feedbackTitle = Html $localeData.home.feedbackTitle
    feedbackBody = Html $localeData.home.feedbackBody
    feedbackContactLabel = Html $localeData.home.feedbackContactLabel
    feedbackEmail = Html $localeData.feedbackEmail
    feedbackCategoryLabel = Html $localeData.home.feedbackCategoryLabel
    feedbackOptions = New-FeedbackOptions -Options $localeData.home.feedbackCategoryOptions
    feedbackContactField = Html $localeData.home.feedbackContactField
    feedbackContactPlaceholder = Html $localeData.home.feedbackContactPlaceholder
    feedbackSubjectLabel = Html $localeData.home.feedbackSubjectLabel
    feedbackSubjectPlaceholder = Html $localeData.home.feedbackSubjectPlaceholder
    feedbackMessageLabel = Html $localeData.home.feedbackMessageLabel
    feedbackMessagePlaceholder = Html $localeData.home.feedbackMessagePlaceholder
    feedbackSubmit = Html $localeData.home.feedbackSubmit
    feedbackNote = Html $localeData.home.feedbackNote
    githubEyebrow = Html $localeData.home.githubEyebrow
    githubTitle = Html $localeData.home.githubTitle
    githubBody = Html $localeData.home.githubBody
    githubCards = New-GitHubCards -Cards $localeData.home.githubCards
    footerAuthor = Html $localeData.footer.author
    footerGitHub = Html $localeData.footer.github
    footerPrivacy = Html $localeData.footer.privacy
    privacyUrl = Html $localeData.privacyUrl
    repositoryUrl = Html $localeData.repositoryUrl
  }

  Write-GeneratedPage -SitePath $homePath -Content (Apply-Template -Template $homeTemplate -Tokens $homeTokens)

  $docsHrefByLocale = @{}
  foreach ($targetLocale in $locales) {
    $docsHrefByLocale[[string]$targetLocale.code] = Convert-RootRelativeHref -FromSitePath $docsPath -TargetSitePath (Get-DocsIndexPath -Manifest $manifest -LocaleCode ([string]$targetLocale.code))
  }

  $docsTokens = @{
    lang = Html $localeCode
    dir = Html $locale.dir
    title = Html $localeData.docsIndex.metaTitle
    description = Html $localeData.docsIndex.metaDescription
    canonicalUrl = Html (Join-SiteUrl -BaseUrl $manifest.siteUrl -Path $docsPath)
    alternateLinks = New-AlternateLinks -Manifest $manifest -Locales $locales -PageKind "docs"
    assetPrefix = Html (Convert-RootRelativeHref -FromSitePath $docsPath -TargetSitePath "/")
    homeUrl = Html (Convert-RootRelativeHref -FromSitePath $docsPath -TargetSitePath $homePath)
    brandTagline = Html $localeData.brand.tagline
    navLabel = Html $localeData.nav.label
    navLinks = New-NavLinks -LocaleData $localeData -HomeHref (Convert-RootRelativeHref -FromSitePath $docsPath -TargetSitePath $homePath) -DocsHref "./" -BlogHref (Convert-RootRelativeHref -FromSitePath $docsPath -TargetSitePath $blogPath) -DiscussionHref "$(Convert-RootRelativeHref -FromSitePath $docsPath -TargetSitePath $homePath)#discussion" -FeedbackHref "$(Convert-RootRelativeHref -FromSitePath $docsPath -TargetSitePath $homePath)#feedback" -GitHubHref "$(Convert-RootRelativeHref -FromSitePath $docsPath -TargetSitePath $homePath)#github" -PrivacyHref $localeData.privacyUrl
    languageSwitch = New-LanguageSwitch -Locales $locales -HrefByLocale $docsHrefByLocale -CurrentLocale $localeCode
    heroEyebrow = Html $localeData.docsIndex.heroEyebrow
    heroTitle = Html $localeData.docsIndex.heroTitle
    heroLead = Html $localeData.docsIndex.heroLead
    actionsLabel = Html $localeData.docsIndex.actionsLabel
    heroActions = @"
            <a class="primary-action" href="$(Html (Convert-RootRelativeHref -FromSitePath $docsPath -TargetSitePath "/$(Get-DocumentPath -Manifest $manifest -DocumentId "site-architecture" -LocaleCode $localeCode)"))">$(Html $localeData.docsIndex.primaryAction)</a>
            <a class="secondary-action" href="$(Html (Convert-RootRelativeHref -FromSitePath $docsPath -TargetSitePath "/$(Get-DocumentPath -Manifest $manifest -DocumentId "readme" -LocaleCode $localeCode)"))">$(Html $localeData.docsIndex.secondaryAction)</a>
"@
    languagePanelLabel = Html $localeData.docsIndex.languagePanelLabel
    languagePanelKicker = Html $localeData.docsIndex.languagePanelKicker
    languagePanelTitle = Html $localeData.docsIndex.languagePanelTitle
    languageList = New-LanguageList -Manifest $manifest -Locales $locales -FromSitePath $docsPath
    fallbackNote = Html $localeData.docsIndex.fallbackNote
    documentsEyebrow = Html $localeData.docsIndex.documentsEyebrow
    documentsTitle = Html $localeData.docsIndex.documentsTitle
    documentLinks = New-DocumentLinks -Manifest $manifest -Documents $localeData.docsIndex.documents -Locales $locales -LocaleCode $localeCode -FromSitePath $docsPath
    footerAuthor = Html $localeData.footer.author
    footerGitHub = Html $localeData.footer.github
    footerPrivacy = Html $localeData.footer.privacy
    privacyUrl = Html $localeData.privacyUrl
    repositoryUrl = Html $localeData.repositoryUrl
  }

  Write-GeneratedPage -SitePath $docsPath -Content (Apply-Template -Template $docsTemplate -Tokens $docsTokens)

  $localePosts = @($blogPosts | Where-Object { $_.locale -eq $localeCode })
  $blogHrefByLocale = @{}
  foreach ($targetLocale in $locales) {
    $blogHrefByLocale[[string]$targetLocale.code] = Convert-RootRelativeHref -FromSitePath $blogPath -TargetSitePath (Get-BlogIndexPath -Manifest $manifest -LocaleCode ([string]$targetLocale.code))
  }

  $blogIndexTokens = @{
    lang = Html $localeCode
    dir = Html $locale.dir
    title = Html $localeData.blog.metaTitle
    description = Html $localeData.blog.metaDescription
    canonicalUrl = Html (Join-SiteUrl -BaseUrl $manifest.siteUrl -Path $blogPath)
    alternateLinks = New-AlternateLinks -Manifest $manifest -Locales $locales -PageKind "blog-index"
    assetPrefix = Html (Convert-RootRelativeHref -FromSitePath $blogPath -TargetSitePath "/")
    homeUrl = Html (Convert-RootRelativeHref -FromSitePath $blogPath -TargetSitePath $homePath)
    brandTagline = Html $localeData.brand.tagline
    navLabel = Html $localeData.nav.label
    navLinks = New-NavLinks -LocaleData $localeData -HomeHref (Convert-RootRelativeHref -FromSitePath $blogPath -TargetSitePath $homePath) -DocsHref (Convert-RootRelativeHref -FromSitePath $blogPath -TargetSitePath $docsPath) -BlogHref "./" -DiscussionHref "$(Convert-RootRelativeHref -FromSitePath $blogPath -TargetSitePath $homePath)#discussion" -FeedbackHref "$(Convert-RootRelativeHref -FromSitePath $blogPath -TargetSitePath $homePath)#feedback" -GitHubHref "$(Convert-RootRelativeHref -FromSitePath $blogPath -TargetSitePath $homePath)#github" -PrivacyHref $localeData.privacyUrl
    languageSwitch = New-LanguageSwitch -Locales $locales -HrefByLocale $blogHrefByLocale -CurrentLocale $localeCode
    heroEyebrow = Html $localeData.blog.heroEyebrow
    heroTitle = Html $localeData.blog.heroTitle
    heroLead = Html $localeData.blog.heroLead
    categoriesTitle = Html $localeData.blog.categoriesTitle
    allPostsTitle = Html $localeData.blog.allPostsTitle
    categoryLinks = New-BlogCategoryLinks -Manifest $manifest -Categories $blogCategories -Posts $blogPosts -LocaleCode $localeCode -FromSitePath $blogPath
    postCards = New-BlogPostCards -Manifest $manifest -Posts $localePosts -Categories $blogCategories -LocaleData $localeData -LocaleCode $localeCode -FromSitePath $blogPath
    footerAuthor = Html $localeData.footer.author
    footerGitHub = Html $localeData.footer.github
    footerPrivacy = Html $localeData.footer.privacy
    privacyUrl = Html $localeData.privacyUrl
    repositoryUrl = Html $localeData.repositoryUrl
  }

  Write-GeneratedPage -SitePath $blogPath -Content (Apply-Template -Template $blogIndexTemplate -Tokens $blogIndexTokens)

  foreach ($category in $blogCategories) {
    $categoryId = [string]$category.id
    $categoryPath = Get-BlogCategoryPath -Manifest $manifest -LocaleCode $localeCode -CategoryId $categoryId
    $categoryLabel = Get-CategoryLabel -Category $category -LocaleCode $localeCode
    $categoryPosts = @($localePosts | Where-Object { $_.category -eq $categoryId })
    $categoryHrefByLocale = @{}
    foreach ($targetLocale in $locales) {
      $categoryHrefByLocale[[string]$targetLocale.code] = Convert-RootRelativeHref -FromSitePath $categoryPath -TargetSitePath (Get-BlogCategoryPath -Manifest $manifest -LocaleCode ([string]$targetLocale.code) -CategoryId $categoryId)
    }

    $categoryTokens = @{
      lang = Html $localeCode
      dir = Html $locale.dir
      title = Html "$categoryLabel | $($localeData.blog.metaTitle)"
      description = Html $localeData.blog.metaDescription
      canonicalUrl = Html (Join-SiteUrl -BaseUrl $manifest.siteUrl -Path $categoryPath)
      alternateLinks = New-AlternateLinks -Manifest $manifest -Locales $locales -PageKind "blog-category" -CategoryId $categoryId
      assetPrefix = Html (Convert-RootRelativeHref -FromSitePath $categoryPath -TargetSitePath "/")
      homeUrl = Html (Convert-RootRelativeHref -FromSitePath $categoryPath -TargetSitePath $homePath)
      brandTagline = Html $localeData.brand.tagline
      navLabel = Html $localeData.nav.label
      navLinks = New-NavLinks -LocaleData $localeData -HomeHref (Convert-RootRelativeHref -FromSitePath $categoryPath -TargetSitePath $homePath) -DocsHref (Convert-RootRelativeHref -FromSitePath $categoryPath -TargetSitePath $docsPath) -BlogHref (Convert-RootRelativeHref -FromSitePath $categoryPath -TargetSitePath $blogPath) -DiscussionHref "$(Convert-RootRelativeHref -FromSitePath $categoryPath -TargetSitePath $homePath)#discussion" -FeedbackHref "$(Convert-RootRelativeHref -FromSitePath $categoryPath -TargetSitePath $homePath)#feedback" -GitHubHref "$(Convert-RootRelativeHref -FromSitePath $categoryPath -TargetSitePath $homePath)#github" -PrivacyHref $localeData.privacyUrl
      languageSwitch = New-LanguageSwitch -Locales $locales -HrefByLocale $categoryHrefByLocale -CurrentLocale $localeCode
      heroEyebrow = Html $localeData.blog.heroEyebrow
      categoryTitle = Html $categoryLabel
      heroLead = Html $localeData.blog.heroLead
      allPostsTitle = Html $localeData.blog.allPostsTitle
      postCards = New-BlogPostCards -Manifest $manifest -Posts $categoryPosts -Categories $blogCategories -LocaleData $localeData -LocaleCode $localeCode -FromSitePath $categoryPath
      blogIndexHref = Html (Convert-RootRelativeHref -FromSitePath $categoryPath -TargetSitePath $blogPath)
      backToBlog = Html $localeData.blog.backToBlog
      footerAuthor = Html $localeData.footer.author
      footerGitHub = Html $localeData.footer.github
      footerPrivacy = Html $localeData.footer.privacy
      privacyUrl = Html $localeData.privacyUrl
      repositoryUrl = Html $localeData.repositoryUrl
    }

    Write-GeneratedPage -SitePath $categoryPath -Content (Apply-Template -Template $blogCategoryTemplate -Tokens $categoryTokens)
  }

  foreach ($post in $localePosts) {
    $postPath = Get-BlogPostPath -Manifest $manifest -LocaleCode $localeCode -Slug ([string]$post.slug)
    $category = @($blogCategories | Where-Object { $_.id -eq $post.category }) | Select-Object -First 1
    $categoryLabel = Get-CategoryLabel -Category $category -LocaleCode $localeCode
    $categoryPath = Get-BlogCategoryPath -Manifest $manifest -LocaleCode $localeCode -CategoryId ([string]$post.category)
    $postHrefByLocale = @{}
    foreach ($targetLocale in $locales) {
      $localizedPost = @($blogPosts | Where-Object { $_.id -eq $post.id -and $_.locale -eq $targetLocale.code }) | Select-Object -First 1
      $targetPath = if ($null -eq $localizedPost) {
        Get-BlogIndexPath -Manifest $manifest -LocaleCode ([string]$targetLocale.code)
      } else {
        Get-BlogPostPath -Manifest $manifest -LocaleCode ([string]$targetLocale.code) -Slug ([string]$localizedPost.slug)
      }
      $postHrefByLocale[[string]$targetLocale.code] = Convert-RootRelativeHref -FromSitePath $postPath -TargetSitePath $targetPath
    }

    $contentPath = Join-Path $Root (([string]$post.contentPath) -replace "/", [System.IO.Path]::DirectorySeparatorChar)
    $content = Get-Content -Raw -Encoding UTF8 -LiteralPath $contentPath

    $postTokens = @{
      lang = Html $localeCode
      dir = Html $locale.dir
      title = Html "$($post.title) | $($localeData.blog.metaTitle)"
      description = Html $post.description
      canonicalUrl = Html (Join-SiteUrl -BaseUrl $manifest.siteUrl -Path $postPath)
      date = Html $post.date
      categoryName = Html $categoryLabel
      alternateLinks = New-AlternateLinks -Manifest $manifest -Locales $locales -PageKind "blog-post" -Post $post -Posts $blogPosts
      assetPrefix = Html (Convert-RootRelativeHref -FromSitePath $postPath -TargetSitePath "/")
      homeUrl = Html (Convert-RootRelativeHref -FromSitePath $postPath -TargetSitePath $homePath)
      brandTagline = Html $localeData.brand.tagline
      navLabel = Html $localeData.nav.label
      navLinks = New-NavLinks -LocaleData $localeData -HomeHref (Convert-RootRelativeHref -FromSitePath $postPath -TargetSitePath $homePath) -DocsHref (Convert-RootRelativeHref -FromSitePath $postPath -TargetSitePath $docsPath) -BlogHref (Convert-RootRelativeHref -FromSitePath $postPath -TargetSitePath $blogPath) -DiscussionHref "$(Convert-RootRelativeHref -FromSitePath $postPath -TargetSitePath $homePath)#discussion" -FeedbackHref "$(Convert-RootRelativeHref -FromSitePath $postPath -TargetSitePath $homePath)#feedback" -GitHubHref "$(Convert-RootRelativeHref -FromSitePath $postPath -TargetSitePath $homePath)#github" -PrivacyHref $localeData.privacyUrl
      languageSwitch = New-LanguageSwitch -Locales $locales -HrefByLocale $postHrefByLocale -CurrentLocale $localeCode
      heroEyebrow = Html $localeData.blog.heroEyebrow
      postTitle = Html $post.title
      postDescription = Html $post.description
      dateLabel = Html $localeData.blog.dateLabel
      categoryLabel = Html $localeData.blog.categoryLabel
      categoryHref = Html (Convert-RootRelativeHref -FromSitePath $postPath -TargetSitePath $categoryPath)
      content = $content
      blogIndexHref = Html (Convert-RootRelativeHref -FromSitePath $postPath -TargetSitePath $blogPath)
      backToBlog = Html $localeData.blog.backToBlog
      footerAuthor = Html $localeData.footer.author
      footerGitHub = Html $localeData.footer.github
      footerPrivacy = Html $localeData.footer.privacy
      privacyUrl = Html $localeData.privacyUrl
      repositoryUrl = Html $localeData.repositoryUrl
    }

    Write-GeneratedPage -SitePath $postPath -Content (Apply-Template -Template $blogPostTemplate -Tokens $postTokens)
  }
}

Copy-Item -LiteralPath (Join-Path $WebsiteRoot "styles.css") -Destination (Join-Path $Root "styles.css") -Force
Copy-Item -LiteralPath (Join-Path $WebsiteRoot "script.js") -Destination (Join-Path $Root "script.js") -Force

Write-Host "Generated localized EvaLauncher website for $($locales.Count) locale(s)."
