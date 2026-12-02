$ErrorActionPreference = "Stop"

# 이 스크립트가 있는 폴더를 프로젝트 폴더로 사용합니다.
$projectDir = $PSScriptRoot
$appDir = Join-Path $projectDir "lib\app"
$sourceName = "smart_grocery_app.dart"
$sourcePath = Join-Path $appDir $sourceName

# BOM 없는 UTF-8로 Dart 파일을 저장합니다.
$utf8 = [System.Text.UTF8Encoding]::new($false)

try {
    if (-not (Test-Path -LiteralPath $sourcePath -PathType Leaf)) {
        throw "원본 파일을 찾을 수 없습니다: $sourcePath"
    }

    $source = [System.IO.File]::ReadAllText($sourcePath, $utf8)

    if ([string]::IsNullOrWhiteSpace($source)) {
        throw "smart_grocery_app.dart가 비어 있습니다."
    }

    # 보내준 원본 코드의 구간 주석을 순서대로 찾습니다.
    $sectionNames = @(
        "공통 함수",
        "앱",
        "빈 화면",
        "리스트 생성 / 수정",
        "품목 추가 시트",
        "기본재료 / 알레르기 공통 선택 페이지"
    )

    $positions = @{}
    $previousIndex = -1

    foreach ($name in $sectionNames) {
        $escapedName = [regex]::Escape($name)

        $pattern = '(?m)^[ \t]*//[ \t]*={3,}[ \t]*\r?\n' +
                   '[ \t]*//[ \t]*' + $escapedName + '[ \t]*\r?\n' +
                   '[ \t]*//[ \t]*={3,}[ \t]*(?:\r?\n|$)'

        $matches = [regex]::Matches($source, $pattern)

        if ($matches.Count -ne 1) {
            throw "'$name' 구간 주석을 정확히 하나 찾지 못했습니다. 발견: $($matches.Count)개"
        }

        $index = $matches[0].Index

        if ($index -le $previousIndex) {
            throw "'$name' 구간의 순서가 예상과 다릅니다."
        }

        $positions[$name] = $index
        $previousIndex = $index
    }

    $commonStart = $positions["공통 함수"]
    $appStart = $positions["앱"]
    $emptyStart = $positions["빈 화면"]
    $listStart = $positions["리스트 생성 / 수정"]
    $entryStart = $positions["품목 추가 시트"]
    $selectionStart = $positions["기본재료 / 알레르기 공통 선택 페이지"]

    # 공통 함수 앞부분: 기존 import
    $imports = $source.Substring(0, $commonStart).Trim()

    if ($imports -notmatch '(?m)^\s*import\s+') {
        throw "원본에서 import 구간을 찾지 못했습니다."
    }

    if ($imports -match '(?m)^\s*part\s+') {
        throw "이미 part 선언이 있습니다. 분할 전 원본인지 확인해 주세요."
    }

    # 원본에서 각 구간을 추출합니다.
    $dataSection = $source.Substring(
        $commonStart,
        $appStart - $commonStart
    ).Trim()

    $homeSection = $source.Substring(
        $appStart,
        $emptyStart - $appStart
    ).Trim()

    $emptySection = $source.Substring(
        $emptyStart,
        $listStart - $emptyStart
    ).Trim()

    # 리스트 생성부터 품목 추가 시트까지는 원본에서 연속됩니다.
    $shoppingSection = $source.Substring(
        $listStart,
        $selectionStart - $listStart
    ).Trim()

    # 공통 선택 페이지부터 파일 끝까지
    $widgetsSection = $source.Substring($selectionStart).Trim()

    if (-not ($listStart -lt $entryStart -and $entryStart -lt $selectionStart)) {
        throw "품목 추가 시트의 위치가 예상과 다릅니다."
    }

    # 분할하기 전에 주요 클래스가 예상 위치에 있는지 확인합니다.
    $checks = @(
        @{ Text = $dataSection;     Name = "class GroceryStore" },
        @{ Text = $dataSection;     Name = "class ShoppingEntry" },
        @{ Text = $dataSection;     Name = "class FoodItem" },
        @{ Text = $homeSection;     Name = "class SmartGroceryApp" },
        @{ Text = $homeSection;     Name = "class HomePage" },
        @{ Text = $emptySection;    Name = "class EmptyState" },
        @{ Text = $shoppingSection; Name = "class GroupFormPage" },
        @{ Text = $shoppingSection; Name = "class ShoppingDetailPage" },
        @{ Text = $shoppingSection; Name = "class EntrySheet" },
        @{ Text = $widgetsSection;  Name = "class SelectionPage" },
        @{ Text = $widgetsSection;  Name = "class RecipeCard" },
        @{ Text = $widgetsSection;  Name = "class HandsFreeCookingPage" }
    )

    foreach ($check in $checks) {
        if (-not $check.Text.Contains($check.Name)) {
            throw "예상 위치에서 '$($check.Name)'을 찾지 못했습니다."
        }
    }

    $newline = "`r`n"
    $partOf = "part of 'smart_grocery_app.dart';" + $newline + $newline

    # smart_grocery_app.dart에 남길 연결 코드
    $mainLibrary = $imports + $newline + $newline +
        "part 'grocery_data.dart';" + $newline +
        "part 'grocery_home.dart';" + $newline +
        "part 'grocery_shopping.dart';" + $newline +
        "part 'grocery_widgets.dart';" + $newline

    $outputs = [ordered]@{
        "grocery_data.dart" = (
            $partOf + $dataSection + $newline
        )
        "grocery_home.dart" = (
            $partOf + $homeSection + $newline
        )
        "grocery_shopping.dart" = (
            $partOf + $shoppingSection + $newline
        )
        "grocery_widgets.dart" = (
            $partOf + $emptySection + $newline + $newline +
            $widgetsSection + $newline
        )
        # 연결 파일은 마지막에 저장합니다.
        "smart_grocery_app.dart" = $mainLibrary
    }

    Write-Host ""
    Write-Host "다음 파일로 자동 분할합니다:"
    foreach ($name in $outputs.Keys) {
        Write-Host "  - $name"
    }

    $nonemptyFiles = @()

    foreach ($name in $outputs.Keys) {
        if ($name -eq $sourceName) {
            continue
        }

        $path = Join-Path $appDir $name

        if (Test-Path -LiteralPath $path) {
            if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
                throw "파일을 만들 위치에 폴더 등이 있습니다: $path"
            }

            if ((Get-Item -LiteralPath $path).Length -gt 0) {
                $nonemptyFiles += $path
            }
        }
    }

    if ($nonemptyFiles.Count -gt 0) {
        Write-Host ""
        Write-Host "다음 파일은 내용이 있으며, 계속하면 백업 후 덮어씁니다:"
        foreach ($path in $nonemptyFiles) {
            Write-Host "  $path"
        }
    }

    Write-Host ""
    $answer = Read-Host "백업 후 분할을 진행할까요? (y/N)"

    if ($answer.Trim().ToLower() -notin @("y", "yes")) {
        Write-Host "취소했습니다. 파일을 변경하지 않았습니다."
        exit 0
    }

    # 백업은 프로젝트 바깥에 생성합니다.
    # Dart 분석 대상에 백업 코드가 함께 잡히지 않도록 하기 위함입니다.
    $parentDir = Split-Path -Parent $projectDir
    $projectName = Split-Path -Leaf $projectDir
    $timestamp = Get-Date -Format "yyyyMMdd_HHmmss_fff"
    $backupDir = Join-Path $parentDir "${projectName}_split_backup_$timestamp"

    New-Item -ItemType Directory -Path $backupDir -ErrorAction Stop | Out-Null

    $existedBefore = @{}

    foreach ($name in $outputs.Keys) {
        $path = Join-Path $appDir $name

        if (Test-Path -LiteralPath $path -PathType Leaf) {
            Copy-Item -LiteralPath $path -Destination (Join-Path $backupDir $name)
            $existedBefore[$name] = $true
        } else {
            $existedBefore[$name] = $false
        }
    }

    Write-Host ""
    Write-Host "백업 폴더: $backupDir"

    try {
        foreach ($name in $outputs.Keys) {
            $path = Join-Path $appDir $name

            [System.IO.File]::WriteAllText(
                $path,
                [string]$outputs[$name],
                $utf8
            )

            Write-Host "완료: $name"
        }
    }
    catch {
        $writeError = $_
        Write-Host ""
        Write-Host "저장 중 오류가 발생하여 백업에서 복구합니다."

        try {
            foreach ($name in $outputs.Keys) {
                $path = Join-Path $appDir $name
                $backupPath = Join-Path $backupDir $name

                if ($existedBefore[$name]) {
                    Copy-Item -LiteralPath $backupPath -Destination $path -Force
                }
                elseif (Test-Path -LiteralPath $path -PathType Leaf) {
                    Remove-Item -LiteralPath $path -Force
                }
            }
        }
        catch {
            throw "자동 복구에도 실패했습니다. 백업 폴더를 확인해 주세요: $backupDir"
        }

        throw "저장에 실패하여 기존 파일로 복구했습니다. 원인: $writeError"
    }

    Write-Host ""
    Write-Host "분할이 완료됐습니다."
    Write-Host "다음 명령으로 오류를 확인하세요: flutter analyze"
    Write-Host ""
    Write-Host "참고: 원본에 있던 코드 오류나 누락된 중괄호는 자동 수정하지 않습니다."
}
catch {
    Write-Host ""
    Write-Host "분할을 완료하지 못했습니다." -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}