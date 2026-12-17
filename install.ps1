# install.ps1 —— 把七个技能安装到 DSH 技能目录
# 用法：
#   .\install.ps1                 安装到 ~/.dsh/skills
#   .\install.ps1 -Force          覆盖已存在的同名技能
#   .\install.ps1 -Target <dir>   安装到指定目录（如项目级 .dsh/skills）

[CmdletBinding()]
param(
    [string]$Target = (Join-Path $HOME '.dsh\skills'),
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$skills = @('architect', 'architect-radical', 'architect-conservative', 'frontend-engineer', 'quality-engineer', 'code-reviewer', 'boss-reviewer')

if (-not (Test-Path $Target)) {
    New-Item -ItemType Directory -Path $Target -Force | Out-Null
    Write-Host "created: $Target"
}

foreach ($s in $skills) {
    $src = Join-Path $here $s
    if (-not (Test-Path (Join-Path $src 'SKILL.md'))) {
        Write-Warning "skip $s (missing SKILL.md at $src)"
        continue
    }
    $dst = Join-Path $Target $s
    if (Test-Path $dst) {
        if (-not $Force) {
            Write-Warning "skip $s (already exists, use -Force to overwrite): $dst"
            continue
        }
        Remove-Item $dst -Recurse -Force
    }
    Copy-Item $src -Destination $dst -Recurse
    Write-Host "installed $s -> $dst"
}

Write-Host ''
Write-Host 'done. keep all seven skills side by side (architect-radical / architect-conservative / frontend-engineer share ../architect/references).'
Write-Host 'enable them in DSH GUI: Settings -> Skills.'
