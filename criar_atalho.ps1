# Cria um atalho "Sentinela" na Area de Trabalho que inicia tudo com um clique,
# sem janela de terminal (aponta para o iniciar_sentinela.vbs).
# Executar (PowerShell):
#   powershell -ExecutionPolicy Bypass -File criar_atalho.ps1
$raiz   = $PSScriptRoot
$alvo   = Join-Path $raiz "iniciar_sentinela.vbs"
$icone  = Join-Path $raiz "projeto_interface\assets\sentinela_icon.ico"
$desktop = [Environment]::GetFolderPath("Desktop")
$atalho = Join-Path $desktop "Sentinela.lnk"

$wsh = New-Object -ComObject WScript.Shell
$lnk = $wsh.CreateShortcut($atalho)
$lnk.TargetPath       = $alvo
$lnk.WorkingDirectory = $raiz
$lnk.Description      = "Inicia o Sentinela (Docker + API + interface)"
$lnk.WindowStyle      = 1
if (Test-Path $icone) {
    $lnk.IconLocation = "$icone,0"
}
$lnk.Save()

Write-Host "Atalho criado em: $atalho"
