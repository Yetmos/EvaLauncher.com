#!/usr/bin/env pwsh
Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$Root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$ManifestPath = Join-Path $Root "docs/_i18n/manifest.json"
$LocaleRoot = Join-Path $Root "website/_i18n"
$WebsiteRoot = Join-Path $Root "website"
$BlogDataPath = Join-Path $Root "website/_blog/posts.json"

function Read-JsonFile {
  param([Parameter(Mandatory = $true)][string]$Path)
  return Get-Content -Raw -Encoding UTF8 -LiteralPath $Path | ConvertFrom-Json
}

function Fail {
  param([Parameter(Mandatory = $true)][string]$Message)
  throw "i18n validation failed: $Message"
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

function Test-RepoPath {
  param([Parameter(Mandatory = $true)][string]$RelativePath)
  $path = Join-Path $Root ($RelativePath -replace "/", [System.IO.Path]::DirectorySeparatorChar)
  return Test-Path -LiteralPath $path
}

function Assert-NoTemplateToken {
  param(
    [Parameter(Mandatory = $true)][string]$Html,
    [Parameter(Mandatory = $true)][string]$Path
  )

  if ($Html -match "{{[^}]+}}") {
    Fail "Generated HTML contains unresolved token '$($Matches[0])': $Path"
  }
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

function Get-RootOutputPath {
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

if (-not (Test-Path -LiteralPath $ManifestPath)) {
  Fail "Missing docs/_i18n/manifest.json."
}

$manifest = Read-JsonFile -Path $ManifestPath
if ([string]::IsNullOrWhiteSpace($manifest.defaultLocale)) {
  Fail "manifest.defaultLocale is required."
}

if ([string]::IsNullOrWhiteSpace($manifest.siteUrl)) {
  Fail "manifest.siteUrl is required."
}

$locales = @($manifest.locales | Where-Object { $_.enabled -ne $false })
if ($locales.Count -eq 0) {
  Fail "At least one enabled locale is required."
}

$defaultLocale = @($locales | Where-Object { $_.code -eq $manifest.defaultLocale }) | Select-Object -First 1
if ($null -eq $defaultLocale) {
  Fail "Default locale '$($manifest.defaultLocale)' is not enabled."
}

foreach ($locale in $locales) {
  foreach ($field in @("code", "nativeLabel", "dir", "tier")) {
    if ([string]::IsNullOrWhiteSpace($locale.$field)) {
      Fail "Locale entry is missing '$field'."
    }
  }

  if ($locale.dir -notin @("ltr", "rtl")) {
    Fail "Locale '$($locale.code)' has invalid dir '$($locale.dir)'."
  }

  $localeFile = Join-Path $LocaleRoot "$($locale.code).json"
  if (-not (Test-Path -LiteralPath $localeFile)) {
    Fail "Missing website locale JSON for '$($locale.code)'."
  }

  $localeData = Read-JsonFile -Path $localeFile
  foreach ($path in @("meta", "brand", "nav", "home", "docsIndex", "blog", "footer", "privacyUrl", "repositoryUrl", "discussionUrl", "feedbackEmail")) {
    if ($null -eq (Get-PropertyValue -Object $localeData -Name $path)) {
      Fail "website/_i18n/$($locale.code).json missing '$path'."
    }
  }

  foreach ($pagePath in @(
    (Get-LocaleHomePath -Manifest $manifest -LocaleCode ([string]$locale.code)),
    (Get-DocsIndexPath -Manifest $manifest -LocaleCode ([string]$locale.code)),
    (Get-BlogIndexPath -Manifest $manifest -LocaleCode ([string]$locale.code))
  )) {
    foreach ($outputPath in @((Get-RootOutputPath -SitePath $pagePath), (Get-WebsiteOutputPath -SitePath $pagePath))) {
      if (-not (Test-Path -LiteralPath $outputPath)) {
        Fail "Missing generated page: $outputPath"
      }

      $html = Get-Content -Raw -Encoding UTF8 -LiteralPath $outputPath
      Assert-NoTemplateToken -Html $html -Path $outputPath
      if ($html -notmatch "<html lang=`"$([regex]::Escape($locale.code))`" dir=`"$([regex]::Escape($locale.dir))`"") {
        Fail "Generated page has incorrect html lang/dir: $outputPath"
      }
      if ($html -notmatch 'rel="canonical"') {
        Fail "Generated page is missing canonical link: $outputPath"
      }
      if ($html -notmatch 'hreflang="x-default"') {
        Fail "Generated page is missing x-default hreflang: $outputPath"
      }
    }
  }

  $homeOutputPath = Get-RootOutputPath -SitePath (Get-LocaleHomePath -Manifest $manifest -LocaleCode ([string]$locale.code))
  $homeHtml = Get-Content -Raw -Encoding UTF8 -LiteralPath $homeOutputPath
  foreach ($fragment in @('id="discussion"', 'id="feedback"', 'id="github"', 'href="#discussion"', 'href="#feedback"', 'href="#github"', 'github.com/Yetmos/EvaLauncher.com', 'mailto:iyetmos@gmail.com')) {
    if ($homeHtml -notmatch [regex]::Escape($fragment)) {
      Fail "Generated home page for '$($locale.code)' is missing '$fragment'."
    }
  }
}

foreach ($document in $manifest.documents) {
  if ([string]::IsNullOrWhiteSpace($document.id)) {
    Fail "A document entry is missing id."
  }
  if ([string]::IsNullOrWhiteSpace($document.source)) {
    Fail "Document '$($document.id)' is missing source."
  }
  if (-not (Test-RepoPath -RelativePath $document.source)) {
    Fail "Document '$($document.id)' source does not exist: $($document.source)"
  }

  foreach ($locale in $locales) {
    if ($locale.code -eq $manifest.defaultLocale) {
      continue
    }

    $status = Get-PropertyValue -Object $document.status -Name $locale.code
    if ([string]::IsNullOrWhiteSpace($status)) {
      Fail "Document '$($document.id)' is missing translation status for '$($locale.code)'."
    }

    $translation = Get-PropertyValue -Object $document.translations -Name $locale.code
    if ($status -ne "missing" -and -not (Test-RepoPath -RelativePath $translation)) {
      Fail "Document '$($document.id)' translation does not exist for '$($locale.code)': $translation"
    }
  }
}

foreach ($asset in $manifest.assets) {
  if ([string]::IsNullOrWhiteSpace($asset.id)) {
    Fail "An asset entry is missing id."
  }
  if (-not (Test-RepoPath -RelativePath $asset.source)) {
    Fail "Asset '$($asset.id)' source does not exist: $($asset.source)"
  }
}

if (-not (Test-Path -LiteralPath $BlogDataPath)) {
  Fail "Missing website/_blog/posts.json."
}

$blogData = Read-JsonFile -Path $BlogDataPath
$blogCategories = @($blogData.categories)
$blogPosts = @($blogData.posts)
if ($blogCategories.Count -eq 0) {
  Fail "website/_blog/posts.json must define at least one category."
}

$localeCodes = @($locales | ForEach-Object { [string]$_.code })
$categoryIds = New-Object System.Collections.Generic.HashSet[string]
foreach ($category in $blogCategories) {
  if ([string]::IsNullOrWhiteSpace($category.id)) {
    Fail "A blog category is missing id."
  }
  if (-not $categoryIds.Add([string]$category.id)) {
    Fail "Duplicate blog category id '$($category.id)'."
  }
}

$slugsByLocale = @{}
foreach ($locale in $locales) {
  $slugsByLocale[[string]$locale.code] = New-Object System.Collections.Generic.HashSet[string]
}

foreach ($post in $blogPosts) {
  foreach ($field in @("id", "locale", "slug", "title", "description", "date", "category", "contentPath")) {
    $value = Get-PropertyValue -Object $post -Name $field
    if ([string]::IsNullOrWhiteSpace([string]$value)) {
      Fail "A blog post is missing '$field'."
    }
  }

  if ([string]$post.locale -notin $localeCodes) {
    Fail "Blog post '$($post.id)' uses unknown or disabled locale '$($post.locale)'."
  }
  if (-not $categoryIds.Contains([string]$post.category)) {
    Fail "Blog post '$($post.id)' references unknown category '$($post.category)'."
  }
  if (-not $slugsByLocale[[string]$post.locale].Add([string]$post.slug)) {
    Fail "Duplicate blog slug '$($post.slug)' for locale '$($post.locale)'."
  }
  if (-not (Test-RepoPath -RelativePath ([string]$post.contentPath))) {
    Fail "Blog post '$($post.id)' content file does not exist: $($post.contentPath)"
  }
  try {
    [void][datetime]::Parse([string]$post.date)
  } catch {
    Fail "Blog post '$($post.id)' has invalid date '$($post.date)'."
  }
}

foreach ($locale in $locales) {
  $localeCode = [string]$locale.code
  foreach ($category in $blogCategories) {
    $categoryPath = Get-BlogCategoryPath -Manifest $manifest -LocaleCode $localeCode -CategoryId ([string]$category.id)
    foreach ($outputPath in @((Get-RootOutputPath -SitePath $categoryPath), (Get-WebsiteOutputPath -SitePath $categoryPath))) {
      if (-not (Test-Path -LiteralPath $outputPath)) {
        Fail "Missing generated blog category page: $outputPath"
      }
      Assert-NoTemplateToken -Html (Get-Content -Raw -Encoding UTF8 -LiteralPath $outputPath) -Path $outputPath
    }
  }

  $localePosts = @($blogPosts | Where-Object { $_.locale -eq $localeCode })
  foreach ($post in $localePosts) {
    $postPath = Get-BlogPostPath -Manifest $manifest -LocaleCode $localeCode -Slug ([string]$post.slug)
    $expectedCanonical = Join-SiteUrl -BaseUrl $manifest.siteUrl -Path $postPath
    foreach ($outputPath in @((Get-RootOutputPath -SitePath $postPath), (Get-WebsiteOutputPath -SitePath $postPath))) {
      if (-not (Test-Path -LiteralPath $outputPath)) {
        Fail "Missing generated blog post page: $outputPath"
      }

      $html = Get-Content -Raw -Encoding UTF8 -LiteralPath $outputPath
      Assert-NoTemplateToken -Html $html -Path $outputPath
      if ($html -notmatch [regex]::Escape("rel=`"canonical`" href=`"$expectedCanonical`"")) {
        Fail "Generated blog post is missing expected canonical URL: $outputPath"
      }
    }
  }
}

Write-Host "EvaLauncher i18n website structure validated for $($locales.Count) locale(s), $($manifest.documents.Count) document(s), and $($blogPosts.Count) blog post(s)."
