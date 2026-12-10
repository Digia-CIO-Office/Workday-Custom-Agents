# Workday Extend App Deployment Script
# Automatisoi upload, promote ja deploy -toiminnot

param(
    [Parameter(Mandatory=$false)]
    [ValidateSet('implementation', 'sandbox', 'production')]
    [string]$PromotionLevel = 'sandbox',
    
    [Parameter(Mandatory=$false)]
    [string]$TenantAlias = 'digia_custdev1',
    
    [Parameter(Mandatory=$false)]
    [switch]$SkipPromote,
    
    [Parameter(Mandatory=$false)]
    [switch]$SkipDeploy,
    
    [Parameter(Mandatory=$false)]
    [switch]$ValidateOnly,
    
    [Parameter(Mandatory=$false)]
    [switch]$Force
)

# Värikoodit outputtiin
function Write-ColorOutput {
    param(
        [string]$Message,
        [string]$Color = 'White'
    )
    Write-Host $Message -ForegroundColor $Color
}

function Write-Step {
    param([string]$Message)
    Write-ColorOutput "`n===> $Message" -Color Cyan
}

function Write-Success {
    param([string]$Message)
    Write-ColorOutput "✓ $Message" -Color Green
}

function Write-Error {
    param([string]$Message)
    Write-ColorOutput "✗ $Message" -Color Red
}

function Write-Warning {
    param([string]$Message)
    Write-ColorOutput "⚠ $Message" -Color Yellow
}

# Pääfunktio
function Deploy-WorkdayApp {
    Write-ColorOutput "`n════════════════════════════════════════════════════" -Color Magenta
    Write-ColorOutput "   Workday Extend App Deployment Automation" -Color Magenta
    Write-ColorOutput "════════════════════════════════════════════════════`n" -Color Magenta

    # Tarkista että ollaan oikeassa hakemistossa
    if (-not (Test-Path "appManifest.json")) {
        Write-Error "appManifest.json ei löydy! Varmista että olet sovelluksen juurihakemistossa."
        exit 1
    }

    # Lue app info
    $manifest = Get-Content "appManifest.json" | ConvertFrom-Json
    $appName = $manifest.name
    $appRefId = $manifest.referenceId

    Write-ColorOutput "Sovellus: $appName" -Color Yellow
    Write-ColorOutput "App Ref ID: $appRefId" -Color Yellow
    Write-ColorOutput "Promotion Level: $PromotionLevel" -Color Yellow
    Write-ColorOutput "Tenant: $TenantAlias`n" -Color Yellow

    # VAIHE 1: Validointi
    Write-Step "1/4 Validoidaan sovellus..."
    $validateResult = wdcli app validate 2>&1
    
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Validointi epäonnistui!"
        Write-Host $validateResult
        exit 1
    }
    
    Write-Success "Validointi onnistui"
    
    if ($ValidateOnly) {
        Write-ColorOutput "`nValidate-only tila - lopetetaan tähän." -Color Yellow
        exit 0
    }

    # VAIHE 2: Upload
    Write-Step "2/4 Ladataan sovellus App Hubiin..."
    $uploadResult = wdcli app upload . 2>&1
    
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Upload epäonnistui!"
        Write-Host $uploadResult
        exit 1
    }
    
    Write-Success "Upload onnistui"

    # VAIHE 3: Promote
    if (-not $SkipPromote) {
        Write-Step "3/4 Promootaan sovellus tasolle: $PromotionLevel..."
        
        # Workday vaatii että promootaan vaihe kerrallaan: Development → Implementation → Sandbox → Production
        # Tarkistetaan onko välitasoja ohitettava
        
        if ($PromotionLevel -eq 'sandbox' -or $PromotionLevel -eq 'production') {
            Write-Host "   Promootaan ensin implementation-tasolle..." -ForegroundColor Yellow
            $promoteImplResult = wdcli app promote $appRefId --target-promotion-level implementation --latest-version 2>&1
            
            if ($LASTEXITCODE -eq 0) {
                Write-Host "   ✓ Implementation-promote onnistui" -ForegroundColor Green
            } else {
                Write-Host "   ⚠ Implementation-promote epäonnistui tai sovellus on jo siellä" -ForegroundColor Yellow
                # Jatketaan silti
            }
        }
        
        if ($PromotionLevel -eq 'production') {
            Write-Host "   Promootaan seuraavaksi sandbox-tasolle..." -ForegroundColor Yellow
            $promoteSandboxResult = wdcli app promote $appRefId --target-promotion-level sandbox --latest-version 2>&1
            
            if ($LASTEXITCODE -eq 0) {
                Write-Host "   ✓ Sandbox-promote onnistui" -ForegroundColor Green
            } else {
                Write-Host "   ⚠ Sandbox-promote epäonnistui tai sovellus on jo siellä" -ForegroundColor Yellow
                # Jatketaan silti
            }
        }
        
        # Viimeinen promote tavoitetasolle
        Write-Host "   Promootaan lopuksi $PromotionLevel-tasolle..." -ForegroundColor Yellow
        $promoteResult = wdcli app promote $appRefId --target-promotion-level $PromotionLevel --latest-version 2>&1
        
        if ($LASTEXITCODE -ne 0) {
            Write-Warning "Promote epäonnistui tai sovellus on jo promootattu"
            Write-Host $promoteResult
            # Jatketaan kuitenkin deployyn
        } else {
            Write-Success "Promote tasolle $PromotionLevel onnistui"
        }
    } else {
        Write-Warning "3/4 Promote ohitettu (--SkipPromote)"
    }

    # VAIHE 4: Deploy
    if (-not $SkipDeploy) {
        Write-Step "4/4 Deployataan sovellus tenanttiisi: $TenantAlias..."
        
        # Kysytään vahvistus ennen deployta (ellei Force-tilassa)
        if (-not $Force) {
            $confirmation = Read-Host "`nHaluatko deployata sovelluksen tenanttiisi? (K/E)"
            
            if ($confirmation -ne 'K' -and $confirmation -ne 'k' -and $confirmation -ne 'Y' -and $confirmation -ne 'y') {
                Write-Warning "Deploy peruttu käyttäjän toimesta"
                exit 0
            }
        } else {
            Write-ColorOutput "   Force-tila: Ohitetaan vahvistus" -Color Yellow
        }
        
        # Deploy (WDCLI ei tue --force flagia, mutta uudelleendeploy ylikirjoittaa automaattisesti)
        $deployResult = wdcli app deploy $appRefId --tenant-alias $TenantAlias --latest-version 2>&1
        
        if ($LASTEXITCODE -ne 0) {
            Write-Error "Deploy epäonnistui!"
            Write-Host $deployResult
            exit 1
        }
        
        Write-Success "Deploy onnistui!"
    } else {
        Write-Warning "4/4 Deploy ohitettu (--SkipDeploy)"
    }

    # Yhteenveto
    Write-ColorOutput "`n════════════════════════════════════════════════════" -Color Green
    Write-ColorOutput "   ✓ VALMIS!" -Color Green
    Write-ColorOutput "════════════════════════════════════════════════════" -Color Green
    
    Write-ColorOutput "`nSovellus '$appName' on nyt:" -Color White
    Write-ColorOutput "  • Ladattu App Hubiin" -Color White
    if (-not $SkipPromote) {
        Write-ColorOutput "  • Promootattu tasolle: $PromotionLevel" -Color White
    }
    if (-not $SkipDeploy) {
        Write-ColorOutput "  • Deployattu tenanttiisi: $TenantAlias" -Color White
    }
    
    Write-ColorOutput "`nVoit nyt testata agenttia tenantissasi!" -Color Cyan
    Write-ColorOutput "Etsi: '$appName' tai '$appRefId'`n" -Color Cyan
}

# Suorita deployment
try {
    Deploy-WorkdayApp
} catch {
    Write-Error "Virhe deployment-prosessissa: $_"
    exit 1
}