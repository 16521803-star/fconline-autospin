# ============================================================
#  spin.ps1 - FC Online Auto-Spin
#  Paste your curl (CMD) command -> spin N times
#  No Python or extra software required.
#  Works on any Windows machine (PowerShell 5.1+).
# ============================================================

# Allow script execution in this process only (safe)
Set-ExecutionPolicy -ExecutionPolicy Bypass -Scope Process -Force 2>$null

# ─── CMD curl parser ────────────────────────────────────────

function Join-ContinuationLines([string]$text) {
    # Lines ending with ^ are continuation lines in CMD
    $lines   = $text -split "`n"
    $pending = ""
    $result  = @()
    foreach ($line in $lines) {
        $r = $line.TrimEnd()
        if ($r.EndsWith("^")) {
            $pending += $r.Substring(0, $r.Length - 1).TrimEnd() + " "
        } else {
            $result += ($pending + $r.Trim())
            $pending = ""
        }
    }
    if ($pending) { $result += $pending.TrimEnd() }
    return ($result -join " ")
}

function Unescape-Cmd([string]$text) {
    # In CMD, ^ escapes the next character: ^X -> X
    # e.g. ^" -> ", ^^ -> ^, ^{ -> {, ^$ -> $
    $sb = [System.Text.StringBuilder]::new($text.Length)
    $i  = 0
    while ($i -lt $text.Length) {
        if ($text[$i] -eq '^' -and ($i + 1) -lt $text.Length) {
            [void]$sb.Append($text[$i + 1])
            $i += 2
        } else {
            [void]$sb.Append($text[$i])
            $i++
        }
    }
    return $sb.ToString()
}

function Split-CurlTokens([string]$line) {
    # Tokenize a curl command respecting double-quoted strings and \" escapes
    $tokens  = @()
    $current = [System.Text.StringBuilder]::new()
    $inQuote = $false
    $i       = 0
    while ($i -lt $line.Length) {
        $c = $line[$i]
        if ($c -eq '"' -and -not $inQuote) {
            # Opening quote
            $inQuote = $true
            $i++
        } elseif ($c -eq '"' -and $inQuote) {
            # Closing quote
            $inQuote = $false
            $i++
        } elseif ($c -eq '\' -and $inQuote -and ($i + 1) -lt $line.Length -and $line[$i + 1] -eq '"') {
            # Escaped quote \" inside a quoted string -> literal "
            [void]$current.Append('"')
            $i += 2
        } elseif ($c -eq ' ' -and -not $inQuote) {
            # Space outside quotes -> token boundary
            if ($current.Length -gt 0) {
                $tokens += $current.ToString()
                [void]$current.Clear()
            }
            $i++
        } else {
            [void]$current.Append($c)
            $i++
        }
    }
    if ($current.Length -gt 0) { $tokens += $current.ToString() }
    return $tokens
}

function Parse-Curl([string]$curlCmd) {
    $tokens  = Split-CurlTokens $curlCmd
    $url     = $null
    $headers = @{}
    $body    = "{}"
    $method  = $null
    $i = 0

    while ($i -lt $tokens.Count) {
        $tok = $tokens[$i]

        if ($tok.ToLower() -eq "curl") {
            $i++

        } elseif ($tok -eq "-H" -or $tok -eq "--header") {
            if (($i + 1) -lt $tokens.Count) {
                $h   = $tokens[$i + 1]
                $idx = $h.IndexOf(": ")
                if ($idx -ge 0) {
                    $key = $h.Substring(0, $idx).ToLower()
                    $val = $h.Substring($idx + 2)
                    $headers[$key] = $val
                }
                $i += 2
            } else { $i++ }

        } elseif ($tok -eq "-b" -or $tok -eq "--cookie") {
            if (($i + 1) -lt $tokens.Count) {
                $headers["cookie"] = $tokens[$i + 1]
                $i += 2
            } else { $i++ }

        } elseif ($tok -eq "--data-raw" -or $tok -eq "--data" -or $tok -eq "-d" -or $tok -eq "--data-binary") {
            if (($i + 1) -lt $tokens.Count) {
                $body = $tokens[$i + 1]
                $i += 2
            } else { $i++ }

        } elseif ($tok -eq "-X" -or $tok -eq "--request") {
            if (($i + 1) -lt $tokens.Count) {
                $method = $tokens[$i + 1].ToUpper()
                $i += 2
            } else { $i++ }

        } else {
            if ($tok -match "^https?://") { $url = $tok }
            $i++
        }
    }

    if (-not $method) { $method = if ($body) { "POST" } else { "GET" } }
    return $url, $headers, $body, $method
}

# ─── Single spin request ────────────────────────────────────

function Do-Spin($spinNum, $url, $headers, $body, $method) {
    # PowerShell handles Content-Type and User-Agent via dedicated params
    $reqHeaders  = @{}
    $contentType = "application/json"
    $userAgent   = "Mozilla/5.0"

    foreach ($key in $headers.Keys) {
        if ($key -eq "content-type")  { $contentType = $headers[$key] }
        elseif ($key -eq "user-agent") { $userAgent   = $headers[$key] }
        else                           { $reqHeaders[$key] = $headers[$key] }
    }

    $label = "  [{0,4}]" -f $spinNum

    try {
        $resp = Invoke-RestMethod `
            -Uri         $url `
            -Method      $method `
            -Headers     $reqHeaders `
            -Body        $body `
            -ContentType $contentType `
            -UserAgent   $userAgent `
            -ErrorAction Stop

        $status    = $resp.status
        $errorCode = $resp.error_code

        if ($status -eq "successful") {
            $spinsLeft = $resp.payload.user.spin_times
            $product   = $resp.payload.reward.product_name
            Write-Host "$label " -NoNewline
            Write-Host "[OK]" -ForegroundColor Green -NoNewline
            Write-Host (" Reward: {0,-45} | Spins left: {1}" -f $product, $spinsLeft)
            return "success"

        } elseif ($errorCode -eq "score_not_enough") {
            Write-Host "$label " -NoNewline
            Write-Host "[!!]" -ForegroundColor Red -NoNewline
            Write-Host " score_not_enough - no spins left."
            return "no_score"

        } else {
            $raw = $resp | ConvertTo-Json -Compress
            Write-Host "$label " -NoNewline
            Write-Host "[??]" -ForegroundColor Yellow -NoNewline
            Write-Host " Unexpected: $raw"
            return "fail"
        }

    } catch {
        Write-Host "$label " -NoNewline
        Write-Host "[ER]" -ForegroundColor Red -NoNewline
        Write-Host " Error: $($_.Exception.Message)"
        return "fail"
    }
}

# ─── Main ───────────────────────────────────────────────────

Clear-Host
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "  FC Online Auto-Spin" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Paste your " -NoNewline
Write-Host "curl (CMD)" -ForegroundColor Yellow -NoNewline
Write-Host " command below."
Write-Host "Press " -NoNewline
Write-Host "Enter on an empty line" -ForegroundColor Yellow -NoNewline
Write-Host " when done:"
Write-Host "------------------------------------------------------------"

# Read multi-line curl input (stop on blank line)
$curlLines = @()
while ($true) {
    $line = Read-Host
    if ($line.Trim() -eq "" -and $curlLines.Count -gt 0) { break }
    $curlLines += $line
}
$curlRaw = $curlLines -join "`n"

if (-not $curlRaw.Trim()) {
    Write-Host "No curl command provided. Exiting." -ForegroundColor Red
    Read-Host "Press Enter to close"
    exit
}

# Parse curl
Write-Host ""
Write-Host "Parsing curl command... " -NoNewline
$joined    = Join-ContinuationLines $curlRaw
$unescaped = Unescape-Cmd $joined
$url, $headers, $body, $method = Parse-Curl $unescaped

if (-not $url) {
    Write-Host "FAILED" -ForegroundColor Red
    Write-Host "Could not find a URL in the curl command." -ForegroundColor Red
    Read-Host "Press Enter to close"
    exit
}

Write-Host "OK" -ForegroundColor Green
Write-Host ("  URL    : {0}" -f $url)
Write-Host ("  Method : {0}" -f $method)
Write-Host ("  Headers: {0} found" -f $headers.Count)
Write-Host ""

# Get number of spins
$n = 0
do {
    $raw = Read-Host "Number of spins (n)"
    $parsed = 0
    if ([int]::TryParse($raw.Trim(), [ref]$parsed) -and $parsed -gt 0) {
        $n = $parsed
    } else {
        Write-Host "  Please enter a positive integer." -ForegroundColor Yellow
    }
} while ($n -le 0)

# Get delay
$delayRaw = Read-Host "Delay between spins in seconds [default 0, press Enter]"
$delay    = 0.0
if ($delayRaw.Trim() -ne "") {
    [double]::TryParse($delayRaw.Trim(), [ref]$delay) | Out-Null
}

Write-Host ""
Write-Host ("Starting {0} spin(s) | Delay: {1}s" -f $n, $delay) -ForegroundColor Cyan
Write-Host "============================================================"

$success   = 0
$failed    = 0
$stoppedAt = $n

for ($i = 1; $i -le $n; $i++) {
    $result = Do-Spin $i $url $headers $body $method

    if     ($result -eq "success")  { $success++ }
    elseif ($result -eq "no_score") { $stoppedAt = $i; break }
    else                            { $failed++ }

    if ($delay -gt 0 -and $i -lt $n) {
        Start-Sleep -Seconds $delay
    }
}

Write-Host "============================================================"
Write-Host "Done!  " -NoNewline
Write-Host ("[OK] Success: {0}" -f $success) -ForegroundColor Green -NoNewline
Write-Host ("   [!!] Failed: {0}" -f $failed) -ForegroundColor $(if ($failed -gt 0) { "Red" } else { "Gray" }) -NoNewline
Write-Host ("   (out of {0} attempts)" -f $stoppedAt)
Write-Host ""
Read-Host "Press Enter to close"
