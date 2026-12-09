$dest = "C:\Applications\OneApp\oneapp_backup_$(Get-Date -Format 'yyyy-MM-dd_HH-mm').zip"
$include = @('lib','assets','android','ios','windows','web','test','pubspec.yaml','pubspec.lock','.metadata','analysis_options.yaml','README.md','.git') | Where-Object { Test-Path $_ }
Compress-Archive -Path $include -DestinationPath $dest -Force