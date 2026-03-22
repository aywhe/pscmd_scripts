# 配置区域
$TargetPath = "C:\"
$OutputFile = "$env:USERPROFILE\Desktop\C_Drive_Deep_Folders.txt"
$MinSizeMB = 200    # 阈值：只列出总大小超过 200MB 的文件夹
$MaxDepth = 10      # 最大深度：防止无限递归，通常 10 层足够深了

Write-Host "?? 开始【深度递归】扫描 C 盘所有层级文件夹..." -ForegroundColor Cyan
Write-Host "规则：检查每一层文件夹，统计其内部所有文件总和" -ForegroundColor Yellow
Write-Host "提示：这需要遍历数百万个文件，预计耗时 3-5 分钟，请耐心等待..." -ForegroundColor Gray
Write-Host "当前进度 (每找到一个超大文件夹会实时显示)..." -ForegroundColor DarkGray

$AllBigFolders = New-Object System.Collections.Generic.List[object]

# 定义递归函数
function Scan-Folder {
    param (
        [string]$Path,
        [int]$CurrentDepth
    )

    if ($CurrentDepth -gt $MaxDepth) { return }

    try {
        # 获取当前文件夹下的所有子项
        $Items = Get-ChildItem -Path $Path -ErrorAction SilentlyContinue -Force
        
        $TotalSize = 0
        $SubDirs = @()

        # 第一步：快速累加当前层文件大小，并收集子文件夹
        foreach ($Item in $Items) {
            if ($Item.PSIsContainer) {
                $SubDirs += $Item
            } else {
                $TotalSize += $Item.Length
            }
        }

        # 第二步：递归计算子文件夹大小
        foreach ($SubDir in $SubDirs) {
            # 递归调用，返回子文件夹的总大小
            $SubSize = Scan-Folder -Path $SubDir.FullName -CurrentDepth ($CurrentDepth + 1)
            $TotalSize += $SubSize
        }

        # 第三步：判断当前文件夹是否达标
        if ($TotalSize -gt ($MinSizeMB * 1MB)) {
            $FolderInfo = [PSCustomObject]@{
                Path = $Path
                SizeMB = [math]::Round($TotalSize / 1MB, 2)
                SizeGB = [math]::Round($TotalSize / 1GB, 2)
                Depth = $CurrentDepth
            }
            $AllBigFolders.Add($FolderInfo)
            
            # 实时反馈（可选，太多会刷屏，这里只在找到特别大的时候提示，或者最后统一输出）
            # Write-Host "发现大文件夹: $($Path) - $($FolderInfo.SizeGB) GB" -ForegroundColor DarkYellow
        }

        return $TotalSize

    } catch {
        # 忽略权限错误
        return 0
    }
}

# 开始执行
$StartTime = Get-Date
Write-Host "正在扫描根目录 $TargetPath ..." -ForegroundColor White

# 启动扫描
Scan-Folder -Path $TargetPath -CurrentDepth 0

$EndTime = Get-Date
$Duration = $EndTime - $StartTime

Write-Host "`n? 扫描完成！耗时：$([math]::Round($Duration.TotalSeconds, 2)) 秒" -ForegroundColor Green
Write-Host "正在整理数据，按大小排序..." -ForegroundColor Cyan

# 排序：从大到小
$SortedResults = $AllBigFolders | Sort-Object SizeMB -Descending

# 限制输出数量 (比如前 50 个)，避免文件太大
$FinalResults = $SortedResults | Select-Object -First 50

if ($FinalResults.Count -gt 0) {
    # 格式化输出
    $DisplayTable = $FinalResults | Format-Table -AutoSize -Property @{Label="Rank";Expression={$_.PSObject.Properties.IndexOf($_)+1}}, @{Label="Size(GB)";Expression={$_.SizeGB}}, @{Label="Size(MB)";Expression={$_.SizeMB}}, Path
    
    # 显示在屏幕
    $DisplayTable | Out-String | Write-Host
    
    # 保存到文件
    $FinalResults | Export-Csv -Path ($OutputFile -replace ".txt", ".csv") -NoTypeInformation -Encoding UTF8
    $FinalResults | Format-Table -AutoSize | Out-File -FilePath $OutputFile -Encoding UTF8

    Write-Host "----------------------------------------" -ForegroundColor Green
    Write-Host "?? 找到 $($FinalResults.Count) 个深层大文件夹 (> ${MinSizeMB}MB)" -ForegroundColor Cyan
    Write-Host "?? 完整报告已保存至桌面：" -ForegroundColor White
    Write-Host "   -> C_Drive_Deep_Folders.txt (推荐查看)" -ForegroundColor Gray
    Write-Host "   -> C_Drive_Deep_Folders.csv (可导入 Excel)" -ForegroundColor Gray
    
    Write-Host "`n?? 建议操作：" -ForegroundColor Yellow
    Write-Host "请打开 txt 文件，查看排名前 5 的路径。" -ForegroundColor White
    Write-Host "如果是 'Temp', 'Cache', 'Log', '.gradle', 'AppData' 等，通常可以安全清理！" -ForegroundColor White
} else {
    Write-Host "?? 未找到大于 ${MinSizeMB}MB 的文件夹。" -ForegroundColor Red
    Write-Host "尝试降低阈值 (如改为 50) 再试一次？" -ForegroundColor Yellow
}