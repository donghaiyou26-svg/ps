Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$ErrorActionPreference = 'Stop'
if ($env:PSAUTO_EXE_ROOT) {
    $script:Root = $env:PSAUTO_EXE_ROOT
} elseif ([System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName -like '*.exe') {
    $script:Root = Split-Path -Parent [System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
} else {
    $script:Root = Split-Path -Parent $MyInvocation.MyCommand.Path
}
$script:ConfigPath = Join-Path $script:Root 'ps-auto-config.json'
$script:LogPath = Join-Path $script:Root 'ps-auto-log.txt'
$script:IsRunning = $false
$script:Timer = New-Object System.Windows.Forms.Timer
$script:Timer.Interval = 180000

function Write-Log($message) {
    $line = "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')  $message"
    Add-Content -LiteralPath $script:LogPath -Value $line -Encoding UTF8
    if ($script:LogBox) {
        $script:LogBox.AppendText($line + [Environment]::NewLine)
    }
}

function Normalize-PathText($value) {
    if ($null -eq $value) { return '' }
    return $value.Trim().Trim('"')
}

function Load-Config {
    if (Test-Path -LiteralPath $script:ConfigPath) {
        try {
            return Get-Content -LiteralPath $script:ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json
        } catch {
            Write-Log "读取配置失败：$($_.Exception.Message)"
        }
    }
    return [pscustomobject]@{
        FolderA = ''
        FolderB = ''
        FolderC = ''
        PhotoshopPath = ''
    }
}

function Save-ConfigFromForm {
    $config = [pscustomobject]@{
        FolderA = Normalize-PathText $script:TxtA.Text
        FolderB = Normalize-PathText $script:TxtB.Text
        FolderC = Normalize-PathText $script:TxtC.Text
        PhotoshopPath = Normalize-PathText $script:TxtPs.Text
    }
    $config | ConvertTo-Json | Set-Content -LiteralPath $script:ConfigPath -Encoding UTF8
    return $config
}

function Select-Folder($textBox) {
    $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
    if ($textBox.Text -and (Test-Path -LiteralPath (Normalize-PathText $textBox.Text))) {
        $dialog.SelectedPath = Normalize-PathText $textBox.Text
    }
    if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $textBox.Text = $dialog.SelectedPath
    }
}

function Select-Photoshop($textBox) {
    $dialog = New-Object System.Windows.Forms.OpenFileDialog
    $dialog.Filter = 'Photoshop|Photoshop.exe|程序|*.exe|所有文件|*.*'
    $dialog.Title = '选择 Photoshop.exe'
    if ($textBox.Text) {
        $path = Normalize-PathText $textBox.Text
        if (Test-Path -LiteralPath $path) {
            $dialog.InitialDirectory = Split-Path -Parent $path
            $dialog.FileName = Split-Path -Leaf $path
        }
    }
    if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $textBox.Text = $dialog.FileName.Trim('"')
    }
}

function Test-Config($config) {
    if (-not (Test-Path -LiteralPath $config.FolderA -PathType Container)) { throw "文件夹A不存在：$($config.FolderA)" }
    if (-not (Test-Path -LiteralPath $config.FolderB -PathType Container)) { throw "文件夹B不存在：$($config.FolderB)" }
    if (-not (Test-Path -LiteralPath $config.FolderC -PathType Container)) { New-Item -ItemType Directory -Path $config.FolderC -Force | Out-Null }
    if (-not (Test-Path -LiteralPath $config.PhotoshopPath -PathType Leaf)) { throw "Ps安装路径不存在：$($config.PhotoshopPath)" }
}

function ConvertTo-JsString($value) {
    return ($value | ConvertTo-Json -Compress)
}

function New-PhotoshopScript($config) {
    $folderA = ConvertTo-JsString $config.FolderA
    $folderB = ConvertTo-JsString $config.FolderB
    $folderC = ConvertTo-JsString $config.FolderC
    return @"
#target photoshop
app.displayDialogs = DialogModes.NO;
var folderA = $folderA;
var folderB = $folderB;
var folderC = $folderC;
var resultLog = [];
function log(s){ resultLog.push(s); }
function slash(p){ return String(p).replace(/\\\\/g, '/'); }
function joinPath(a,b){ return slash(a).replace(/[\\\\\/]$/,'') + '/' + b; }
function ensureFolder(path){ var f = new Folder(path); if(!f.exists){ f.create(); } return f; }
function baseName(file){ return decodeURI(file.name).replace(/\.[^\.]+$/, ''); }
function extLower(file){ var m = decodeURI(file.name).match(/\.([^\.]+)$/); return m ? m[1].toLowerCase() : ''; }
function allLayers(container, out){
    for(var i=0;i<container.layers.length;i++){
        var layer = container.layers[i];
        out.push(layer);
        if(layer.typename == 'LayerSet') allLayers(layer, out);
    }
    return out;
}
function layerNameHas(layer, text){ return String(layer.name).indexOf(text) >= 0; }
function layerNameNotHas(layer, text){ return String(layer.name).indexOf(text) < 0; }
function lastTwoDigitsFromLayerName(name){
    var s = String(name).replace(/\s/g, '');
    var m = s.match(/(\d{2})$/);
    if(m) return m[1];
    m = s.match(/(\d{2})(?!.*\d)/);
    return m ? m[1] : '';
}
function findLayerByName(container, name){
    var layers = allLayers(container, []);
    for(var i=0;i<layers.length;i++){
        if(String(layers[i].name) == name) return layers[i];
    }
    return null;
}
function findFirstLayerContaining(container, text){
    var layers = allLayers(container, []);
    for(var i=0;i<layers.length;i++){
        if(String(layers[i].name).indexOf(text) >= 0) return layers[i];
    }
    return null;
}
function removeLayer(layer){
    try { layer.remove(); } catch(e) {}
}
function placeFile(file){
    var desc = new ActionDescriptor();
    desc.putPath(charIDToTypeID('null'), file);
    desc.putEnumerated(charIDToTypeID('FTcs'), charIDToTypeID('QCSt'), charIDToTypeID('Qcsa'));
    executeAction(charIDToTypeID('Plc '), desc, DialogModes.NO);
    return app.activeDocument.activeLayer;
}
function fitLayerToCanvas(layer, doc){
    app.activeDocument.activeLayer = layer;
    var b = layer.bounds;
    var left = b[0].as('px');
    var top = b[1].as('px');
    var right = b[2].as('px');
    var bottom = b[3].as('px');
    var w = right - left;
    var h = bottom - top;
    if(w <= 0 || h <= 0) return;
    var sw = doc.width.as('px') / w * 100;
    var sh = doc.height.as('px') / h * 100;
    layer.resize(sw, sh, AnchorPosition.MIDDLECENTER);
    b = layer.bounds;
    left = b[0].as('px');
    top = b[1].as('px');
    right = b[2].as('px');
    bottom = b[3].as('px');
    layer.translate((doc.width.as('px') - (right - left)) / 2 - left, (doc.height.as('px') - (bottom - top)) / 2 - top);
}
function replaceTextLayer(doc, layerName, text){
    var layer = findLayerByName(doc, layerName);
    if(layer && layer.kind == LayerKind.TEXT){
        layer.textItem.contents = text;
        return true;
    }
    var layers = allLayers(doc, []);
    for(var i=0;i<layers.length;i++){
        if(layers[i].kind == LayerKind.TEXT && String(layers[i].name).toLowerCase() == String(layerName).toLowerCase()){
            layers[i].textItem.contents = text;
            return true;
        }
    }
    return false;
}
function replaceImageLayerInSmartObject(imageFile, goodsNo){
    var soDoc = app.activeDocument;
    replaceTextLayer(soDoc, 'tag', goodsNo);
    var oldLayer = findFirstLayerContaining(soDoc, 'Layers');
    var newLayer = placeFile(imageFile);
    newLayer.name = 'Layers';
    fitLayerToCanvas(newLayer, soDoc);
    if(oldLayer) removeLayer(oldLayer);
    soDoc.save();
    soDoc.close(SaveOptions.SAVECHANGES);
}
function editSmartObject(layer){
    app.activeDocument.activeLayer = layer;
    executeAction(stringIDToTypeID('placedLayerEditContents'), new ActionDescriptor(), DialogModes.NO);
}
function saveJpg(doc, outFile){
    var opt = new JPEGSaveOptions();
    opt.quality = 12;
    opt.embedColorProfile = true;
    opt.formatOptions = FormatOptions.STANDARDBASELINE;
    opt.matte = MatteType.NONE;
    doc.saveAs(outFile, opt, true, Extension.LOWERCASE);
}
function processTemplate(templateFile, inputFolder, goodsNo, outFolderPath){
    var templateBase = baseName(templateFile);
    var doc = app.open(templateFile);
    try {
        var layers = allLayers(doc, []);
        for(var i=0;i<layers.length;i++){
            var layer = layers[i];
            if(layerNameHas(layer, 'Layers') && layerNameNotHas(layer, '拷贝')){
                var g = lastTwoDigitsFromLayerName(layer.name);
                if(!g){ log('跳过图层，未找到两位数字：' + layer.name); continue; }
                var jpg = new File(joinPath(inputFolder.fsName, g + '.jpg'));
                var png = new File(joinPath(inputFolder.fsName, g + '.png'));
                var imageFile = jpg.exists ? jpg : (png.exists ? png : null);
                if(!imageFile){ log('找不到图片：' + inputFolder.fsName + '/' + g + '.jpg 或 .png'); continue; }
                doc.activeLayer = layer;
                editSmartObject(layer);
                replaceImageLayerInSmartObject(imageFile, goodsNo);
                app.activeDocument = doc;
            }
        }
        ensureFolder(outFolderPath);
        saveJpg(doc, new File(joinPath(outFolderPath, goodsNo + '-' + templateBase + '.jpg')));
        log('完成：' + goodsNo + '-' + templateBase + '.jpg');
    } finally {
        try { doc.close(SaveOptions.DONOTSAVECHANGES); } catch(e) {}
    }
}
function main(){
    var a = new Folder(folderA);
    var b = new Folder(folderB);
    var c = new Folder(folderC);
    if(!a.exists) throw new Error('文件夹A不存在：' + folderA);
    if(!b.exists) throw new Error('文件夹B不存在：' + folderB);
    ensureFolder(c.fsName);
    var inputFolders = a.getFiles(function(x){ return x instanceof Folder; });
    for(var i=0;i<inputFolders.length;i++){
        var h = inputFolders[i];
        var goodsNo = decodeURI(h.name);
        var styleNo = goodsNo.split('-')[0];
        var d = new Folder(joinPath(b.fsName, styleNo));
        if(!d.exists){ log('找不到款号文件夹：' + d.fsName); continue; }
        var outFolderPath = joinPath(c.fsName, goodsNo);
        var files = d.getFiles(function(x){ return x instanceof File && /\.(psd|tif|tiff)$/i.test(x.name); });
        for(var j=0;j<files.length;j++){
            try { processTemplate(files[j], h, goodsNo, outFolderPath); }
            catch(e){ log('处理失败：' + goodsNo + ' / ' + decodeURI(files[j].name) + ' / ' + e.message); }
        }
    }
}
try { main(); }
catch(e){ log('总任务失败：' + e.message); }
var logFile = new File(joinPath(folderC, 'ps-auto-last-run.log'));
logFile.encoding = 'UTF8';
logFile.open('w');
for(var li=0;li<resultLog.length;li++) logFile.writeln(resultLog[li]);
logFile.close();
"@
}

function Invoke-PhotoshopJob {
    if ($script:IsRunning) {
        Write-Log '上一次任务还在运行，本轮跳过。'
        return
    }
    $script:IsRunning = $true
    try {
        $config = Save-ConfigFromForm
        Test-Config $config
        Write-Log '开始执行 Photoshop 自动处理。'
        $jsx = New-PhotoshopScript $config
        $jsxPath = Join-Path $env:TEMP ('ps-auto-' + [guid]::NewGuid().ToString('N') + '.jsx')
        Set-Content -LiteralPath $jsxPath -Value $jsx -Encoding UTF8
        $process = Start-Process -FilePath $config.PhotoshopPath -ArgumentList @('-r', $jsxPath) -PassThru
        $process.WaitForExit()
        Start-Sleep -Milliseconds 500
        $lastRunLog = Join-Path $config.FolderC 'ps-auto-last-run.log'
        if (Test-Path -LiteralPath $lastRunLog) {
            Get-Content -LiteralPath $lastRunLog -Encoding UTF8 | ForEach-Object { if ($_ -ne '') { Write-Log $_ } }
        }
        Remove-Item -LiteralPath $jsxPath -Force -ErrorAction SilentlyContinue
        Write-Log '本轮执行结束。'
    } catch {
        Write-Log "执行失败：$($_.Exception.Message)"
    } finally {
        $script:IsRunning = $false
    }
}

function New-Row($form, $labelText, $top, $browseAction) {
    $label = New-Object System.Windows.Forms.Label
    $label.Text = $labelText
    $label.Left = 15
    $label.Top = $top + 5
    $label.Width = 210
    $form.Controls.Add($label)
    $text = New-Object System.Windows.Forms.TextBox
    $text.Left = 225
    $text.Top = $top
    $text.Width = 520
    $form.Controls.Add($text)
    $button = New-Object System.Windows.Forms.Button
    $button.Text = '浏览'
    $button.Left = 755
    $button.Top = $top - 1
    $button.Width = 70
    $button.Height = 24
    $button.Add_Click($browseAction.GetNewClosure())
    $form.Controls.Add($button)
    return $text
}

$form = New-Object System.Windows.Forms.Form
$form.Text = '每3分钟 Photoshop 自动处理'
$form.StartPosition = 'CenterScreen'
$form.Width = 860
$form.Height = 520
$form.MaximizeBox = $false

$script:TxtA = New-Row $form '文件夹A：非定制单子-片图输入文件夹' 20 { Select-Folder $script:TxtA }
$script:TxtB = New-Row $form '文件夹B：工厂刀图_样机' 60 { Select-Folder $script:TxtB }
$script:TxtC = New-Row $form '文件夹C：非定制单子-刀图输出文件夹' 100 { Select-Folder $script:TxtC }
$script:TxtPs = New-Row $form 'Ps的安装路径' 140 { Select-Photoshop $script:TxtPs }

$buttonSave = New-Object System.Windows.Forms.Button
$buttonSave.Text = '保存配置'
$buttonSave.Left = 225
$buttonSave.Top = 182
$buttonSave.Width = 100
$buttonSave.Add_Click({ Save-ConfigFromForm | Out-Null; Write-Log '配置已保存。' })
$form.Controls.Add($buttonSave)

$buttonRun = New-Object System.Windows.Forms.Button
$buttonRun.Text = '立即执行一次'
$buttonRun.Left = 340
$buttonRun.Top = 182
$buttonRun.Width = 110
$buttonRun.Add_Click({ Invoke-PhotoshopJob })
$form.Controls.Add($buttonRun)

$buttonStart = New-Object System.Windows.Forms.Button
$buttonStart.Text = '开始每3分钟执行'
$buttonStart.Left = 465
$buttonStart.Top = 182
$buttonStart.Width = 135
$buttonStart.Add_Click({
    Save-ConfigFromForm | Out-Null
    $script:Timer.Start()
    Write-Log '已启动定时执行，每3分钟运行一次，并立即执行一轮。'
    Invoke-PhotoshopJob
})
$form.Controls.Add($buttonStart)

$buttonStop = New-Object System.Windows.Forms.Button
$buttonStop.Text = '停止定时'
$buttonStop.Left = 615
$buttonStop.Top = 182
$buttonStop.Width = 90
$buttonStop.Add_Click({ $script:Timer.Stop(); Write-Log '已停止定时执行。' })
$form.Controls.Add($buttonStop)

$script:LogBox = New-Object System.Windows.Forms.TextBox
$script:LogBox.Left = 15
$script:LogBox.Top = 225
$script:LogBox.Width = 810
$script:LogBox.Height = 220
$script:LogBox.Multiline = $true
$script:LogBox.ScrollBars = 'Vertical'
$script:LogBox.ReadOnly = $true
$form.Controls.Add($script:LogBox)

$config = Load-Config
$script:TxtA.Text = Normalize-PathText $config.FolderA
$script:TxtB.Text = Normalize-PathText $config.FolderB
$script:TxtC.Text = Normalize-PathText $config.FolderC
$script:TxtPs.Text = Normalize-PathText $config.PhotoshopPath

$script:Timer.Add_Tick({ Invoke-PhotoshopJob })
[void]$form.ShowDialog()
