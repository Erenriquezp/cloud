
## 1. Instalar las tres herramientas

```powershell
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$tools = "$HOME\Tools"
$temp = "$env:TEMP\pc-cero"
New-Item -ItemType Directory -Force $tools, $temp | Out-Null

# Terraform
Invoke-WebRequest "https://releases.hashicorp.com/terraform/1.17.1/terraform_1.17.1_windows_amd64.zip" -OutFile "$temp\terraform.zip" -UseBasicParsing
Expand-Archive "$temp\terraform.zip" -DestinationPath "$tools\terraform" -Force

# AWS CLI (extrae el instalador, sin instalar en el sistema)
Invoke-WebRequest "https://awscli.amazonaws.com/AWSCLIV2.msi" -OutFile "$temp\aws.msi" -UseBasicParsing
Start-Process msiexec.exe -ArgumentList "/a `"$temp\aws.msi`" /qn TARGETDIR=`"$tools\awscli`"" -Wait

# Git portable
$release = Invoke-RestMethod "https://api.github.com/repos/git-for-windows/git/releases/latest"
$asset = $release.assets | Where-Object { $_.name -like "PortableGit-*-64-bit.7z.exe" } | Select-Object -First 1
Invoke-WebRequest $asset.browser_download_url -OutFile "$temp\git.exe" -UseBasicParsing
Start-Process "$temp\git.exe" -ArgumentList "-o`"$tools\git`" -y" -Wait

# PATH del usuario y de esta terminal
$rutas = "$tools\terraform;$tools\awscli\Amazon\AWSCLIV2;$tools\git\cmd"
$pathUsuario = [Environment]::GetEnvironmentVariable("Path", "User")
if ($pathUsuario -notlike "*$tools\terraform*") {
    [Environment]::SetEnvironmentVariable("Path", "$pathUsuario;$rutas", "User")
}
$env:Path = "$rutas;$env:Path"
```

Comprobar:

```powershell
terraform -version
aws --version
git --version
```