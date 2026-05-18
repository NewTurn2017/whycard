# whycard installer (Windows PowerShell 5.1+ / PowerShell 7+)
#
# Usage:
#   irm https://raw.githubusercontent.com/NewTurn2017/whycard/main/install.ps1 | iex
#
# Env overrides:
#   $env:WHYCARD_BRANCH         = 'main'
#   $env:WHYCARD_DIR            = 'C:\path\to\dest'   # force single target
#   $env:WHYCARD_NO_CLIPBOARD   = '1'
#   $env:WHYCARD_DRY_RUN        = '1'

$ErrorActionPreference = 'Stop'

$Repo   = 'NewTurn2017/whycard'
$Branch = if ($env:WHYCARD_BRANCH) { $env:WHYCARD_BRANCH } else { 'main' }

# ---- pretty print ---------------------------------------------------------
function Write-Hdr  ($m) { Write-Host ""; Write-Host $m -ForegroundColor White }
function Write-Info ($m) { Write-Host "› " -NoNewline -ForegroundColor Blue;   Write-Host $m }
function Write-Ok   ($m) { Write-Host "✓ " -NoNewline -ForegroundColor Green;  Write-Host $m }
function Write-Warn ($m) { Write-Host "! " -NoNewline -ForegroundColor Yellow; Write-Host $m }
function Write-Err  ($m) { Write-Host "✗ " -NoNewline -ForegroundColor Red;    Write-Host $m }

Write-Host ""
Write-Host "whycard" -ForegroundColor Cyan -NoNewline
Write-Host "  — 가르치는 AI 코딩 도우미"
Write-Host "https://github.com/$Repo" -ForegroundColor DarkGray
Write-Host ""

# ---- download -------------------------------------------------------------
$Tmp     = Join-Path $env:TEMP "whycard-install-$(Get-Random)"
$Archive = "$Tmp.zip"
$Url     = "https://codeload.github.com/$Repo/zip/refs/heads/$Branch"

try {
  Write-Info "다운로드 중 ($Branch)..."
  New-Item -ItemType Directory -Path $Tmp -Force | Out-Null
  Invoke-WebRequest -Uri $Url -OutFile $Archive -UseBasicParsing
  Expand-Archive -Path $Archive -DestinationPath $Tmp -Force
  $Src = (Get-ChildItem -Directory -Path $Tmp | Select-Object -First 1).FullName
  if (-not (Test-Path (Join-Path $Src 'SKILL.md'))) {
    throw "다운로드된 아카이브에서 SKILL.md를 찾을 수 없습니다."
  }
  Write-Ok "다운로드 완료"
} catch {
  Write-Err "다운로드 실패: $($_.Exception.Message)"
  Write-Err "URL: $Url"
  exit 1
}

# ---- detect targets -------------------------------------------------------
$Targets      = New-Object System.Collections.Generic.List[object]
$DesktopHints = New-Object System.Collections.Generic.List[string]

function Add-Target ($label, $path) {
  $Targets.Add([pscustomobject]@{ Label = $label; Path = $path }) | Out-Null
}

if ($env:WHYCARD_DIR) {
  Add-Target 'Custom ($env:WHYCARD_DIR)' $env:WHYCARD_DIR
} else {
  $ClaudeRoot = Join-Path $env:USERPROFILE '.claude'
  $CodexRoot  = Join-Path $env:USERPROFILE '.codex'

  if (Test-Path $ClaudeRoot) {
    Add-Target 'Claude Code (CLI)' (Join-Path $ClaudeRoot 'skills\whycard')
  }
  if (Test-Path $CodexRoot) {
    Add-Target 'Codex CLI' (Join-Path $CodexRoot 'skills\whycard')
  }

  $ClaudeDesktop = Join-Path $env:APPDATA 'Claude'
  $ChatGptDesktop = Join-Path $env:APPDATA 'ChatGPT'
  if (Test-Path $ClaudeDesktop)  { $DesktopHints.Add('Claude Desktop (Windows)')   | Out-Null }
  if (Test-Path $ChatGptDesktop) { $DesktopHints.Add('ChatGPT Desktop (Windows)') | Out-Null }
}

if ($Targets.Count -eq 0 -and $DesktopHints.Count -eq 0) {
  Write-Warn 'Claude Code, Codex CLI, Claude/ChatGPT Desktop 어느 것도 감지하지 못했어요.'
  Write-Warn 'README의 Manual install 섹션 참고 또는 $env:WHYCARD_DIR 로 강제 지정 가능합니다.'
  exit 2
}

# ---- show plan ------------------------------------------------------------
Write-Hdr '설치 위치'
foreach ($t in $Targets) {
  Write-Host ("  {0,-20}  →  {1}" -f $t.Label, $t.Path) -ForegroundColor Cyan
}
foreach ($h in $DesktopHints) {
  Write-Host ("  {0,-20}  →  수동 안내 (자동 폴더 없음)" -f $h) -ForegroundColor Yellow
}

if ($env:WHYCARD_DRY_RUN) {
  Write-Warn 'DRY RUN: 실제로 복사하지 않았습니다.'
  exit 0
}

# ---- install --------------------------------------------------------------
Write-Host ''
foreach ($t in $Targets) {
  $Tgt = $t.Path
  $Lbl = $t.Label

  if ((Test-Path $Tgt) -and (Get-ChildItem -Force $Tgt | Where-Object { $_.Name -ne '.gitkeep' })) {
    $Backup = "$Tgt.bak.$(Get-Date -Format 'yyyyMMdd-HHmmss')"
    Write-Info "$Lbl: 기존 설치 백업 → $Backup"
    Move-Item $Tgt $Backup
  }

  New-Item -ItemType Directory -Path $Tgt -Force | Out-Null
  Copy-Item -Path (Join-Path $Src '*') -Destination $Tgt -Recurse -Force

  foreach ($strip in @('.git', '.git.bak', 'install.sh', 'install.ps1')) {
    $p = Join-Path $Tgt $strip
    if (Test-Path $p) { Remove-Item -Recurse -Force $p }
  }

  Write-Ok "$Lbl 설치 완료"
}

# ---- desktop guidance -----------------------------------------------------
if ($DesktopHints.Count -gt 0) {
  Write-Hdr 'Desktop 앱 사용 안내'
  Write-Host @"
Desktop 앱은 OS 레벨 'skills 폴더'를 자동 로드하지 않아서
SKILL.md 본문을 Project / Custom Instructions에 붙여넣어야 동작해요.

  1. Claude Desktop:  메뉴 → Projects → 새 Project → 'Custom Instructions'
  2. ChatGPT Desktop: Settings → Personalization → Custom Instructions
  3. 아래 파일을 통째로 붙여넣으세요:

     $Src\SKILL.md
"@ -ForegroundColor DarkGray

  if (-not $env:WHYCARD_NO_CLIPBOARD) {
    try {
      Get-Content (Join-Path $Src 'SKILL.md') -Raw | Set-Clipboard
      Write-Ok 'SKILL.md 본문을 클립보드에 복사했습니다. 그대로 붙여넣으세요.'
    } catch {
      Write-Warn "클립보드 복사 실패: $($_.Exception.Message)"
    }
  }
}

# ---- next steps -----------------------------------------------------------
Write-Hdr '다음 단계'
Write-Host '  1. Claude Code / Codex CLI를 새 세션으로 다시 켜면 스킬이 자동 인식됩니다.'
Write-Host '  2. 켜고 끄는 명령: '         -NoNewline
Write-Host "'와이카드 켜줘'" -ForegroundColor Cyan -NoNewline
Write-Host ' / '                              -NoNewline
Write-Host "'와이카드 꺼줘'" -ForegroundColor Cyan -NoNewline
Write-Host '  (구 ''딥티치''도 별칭)' -ForegroundColor DarkGray
Write-Host '  3. 강도 조절: '                 -NoNewline
Write-Host "'압축 모드'"   -ForegroundColor Cyan -NoNewline
Write-Host ' (Mini만) / '                     -NoNewline
Write-Host "'Enhanced로 자세히'" -ForegroundColor Cyan

Write-Host ''
Write-Host "문서: https://github.com/$Repo" -ForegroundColor DarkGray
Write-Host ''
