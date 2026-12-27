# Loads the program's functions without starting it, for the logic tests.
# They also run with PowerShell 7 on other systems, so nothing here may call Windows.

$ErrorActionPreference = 'Stop'
$scriptFile = Join-Path (Split-Path $PSScriptRoot) 'ghost-input-tracker.ps1'
$errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($scriptFile, [ref]$null, [ref]$errors)
if ($errors) { throw "ghost-input-tracker.ps1 does not parse: $($errors[0])" }

# The C# part
$csharp = $ast.Find({ $args[0] -is [System.Management.Automation.Language.StringConstantExpressionAst] -and $args[0].Value -match 'class InputGuard' }, $true).Value
Add-Type -TypeDefinition $csharp

# Functions, and the lists of rules they use
foreach ($node in $ast.EndBlock.Statements) {
    $isFunction = $node -is [System.Management.Automation.Language.FunctionDefinitionAst]
    $isRule = $node -is [System.Management.Automation.Language.AssignmentStatementAst] -and
        $node.Left.Extent.Text -in '$neverLearn', '$alwaysAlert', '$inputTools', '$remotePattern', '$unusualFolder', '$appVersion', '$appName'
    if ($isFunction -or $isRule) { . ([scriptblock]::Create($node.Extent.Text)) }
}

# Settings go to a scratch folder
$dataFolder = Join-Path ([IO.Path]::GetTempPath()) "ghost-input-tracker-test-$PID"
[void](New-Item -ItemType Directory -Path $dataFolder -Force)
$logFile = Join-Path $dataFolder 'ghost-input-tracker.log'
$trustFile = Join-Path $dataFolder 'trusted-programs.txt'
$knownFile = Join-Path $dataFolder 'known-devices.txt'
$signatureFile = Join-Path $dataFolder 'signatures.txt'
$onlineFile = Join-Path $dataFolder 'known-programs.txt'

$private = [Reflection.BindingFlags]'NonPublic, Static'

function Assert-Equal($Actual, $Expected, [string]$What) {
    if ("$Actual" -cne "$Expected") { throw "FAILED $What`n  expected: $Expected`n  got:      $Actual" }
    Write-Host "OK $What"
}
