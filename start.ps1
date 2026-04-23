$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$backendDir = Join-Path $root "backend"
$frontendDir = Join-Path $root "frontend"
$backendVenv = Join-Path $backendDir "venv"
$backendPython = Join-Path $backendVenv "Scripts\python.exe"
$backendPip = Join-Path $backendVenv "Scripts\pip.exe"
$frontendNodeModules = Join-Path $frontendDir "node_modules"
$logsDir = Join-Path $root "logs"
$backendLog = Join-Path $logsDir "backend.log"
$backendErrLog = Join-Path $logsDir "backend-error.log"
$frontendLog = Join-Path $logsDir "frontend.log"
$frontendErrLog = Join-Path $logsDir "frontend-error.log"
$backendJob = $null
$frontendJob = $null

function Test-Url($url) {
  try {
    $response = Invoke-WebRequest -UseBasicParsing $url -TimeoutSec 2
    return $response.StatusCode -ge 200 -and $response.StatusCode -lt 500
  } catch {
    return $false
  }
}

Write-Host ""
Write-Host "========================================"
Write-Host "  MediClear AI - Windows startup"
Write-Host "========================================"
Write-Host ""

if (-not (Test-Path $backendVenv)) {
  Write-Host "Creating backend virtual environment..."
  Push-Location $backendDir
  try {
    python -m venv venv
  } finally {
    Pop-Location
  }
}

Write-Host "Installing backend dependencies..."
Push-Location $backendDir
try {
  & $backendPip install -r requirements.txt

  if (-not (Test-Path ".env")) {
    Copy-Item ".env.example" ".env"
    Write-Host "Created backend\.env from .env.example"
  }
} finally {
  Pop-Location
}

if (-not (Test-Path $frontendNodeModules)) {
  Write-Host "Installing frontend dependencies..."
  Push-Location $frontendDir
  try {
    npm install
  } finally {
    Pop-Location
  }
}

if (-not (Test-Path $logsDir)) {
  New-Item -ItemType Directory -Path $logsDir | Out-Null
}

$backendReady = Test-Url "http://localhost:8000/api/health"
if ($backendReady) {
  Write-Host "Backend already running on http://localhost:8000"
} else {
  Write-Host ""
  Write-Host "Starting backend on http://localhost:8000 ..."
  $backendJob = Start-Process -FilePath $backendPython -ArgumentList "-m", "uvicorn", "main:app", "--reload", "--port", "8000" -WorkingDirectory $backendDir -RedirectStandardOutput $backendLog -RedirectStandardError $backendErrLog -PassThru

  for ($i = 0; $i -lt 30; $i++) {
    Start-Sleep -Seconds 1
    if ($backendJob.HasExited) {
      Write-Host "Backend exited during startup. Check logs\backend.log and logs\backend-error.log"
      exit 1
    }
    if (Test-Url "http://localhost:8000/api/health") {
      $backendReady = $true
      break
    }
  }

  if (-not $backendReady) {
    Write-Host "Backend did not become ready on localhost:8000. Check logs\backend.log and logs\backend-error.log"
    exit 1
  }
}

$frontendReady = Test-Url "http://localhost:3000"
if ($frontendReady) {
  Write-Host "Frontend already running on http://localhost:3000"
} else {
  Write-Host "Starting frontend on http://localhost:3000 ..."
  $frontendJob = Start-Process -FilePath "npm.cmd" -ArgumentList "run", "dev" -WorkingDirectory $frontendDir -RedirectStandardOutput $frontendLog -RedirectStandardError $frontendErrLog -PassThru
}

Write-Host ""
Write-Host "App:      http://localhost:3000"
Write-Host "API docs: http://localhost:8000/api/docs"
Write-Host ""
Write-Host "Patient login: rahul@example.com / patient123"
Write-Host "Doctor login:  doctor@example.com / doctor123"
Write-Host ""
if ($backendJob) {
  Write-Host "Backend PID: $($backendJob.Id)"
}
if ($frontendJob) {
  Write-Host "Frontend PID: $($frontendJob.Id)"
}
Write-Host "Backend log: $backendLog"
Write-Host "Backend error log: $backendErrLog"
Write-Host "Frontend log: $frontendLog"
Write-Host "Frontend error log: $frontendErrLog"
Write-Host ""
Write-Host "If you started new processes here, stop them with Stop-Process -Id <pid>"
