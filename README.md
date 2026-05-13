# Photoshop 每3分钟自动处理程序

这是一个 Windows PowerShell 桌面小程序，用于每 3 分钟自动调用 Photoshop，批量打开 PSD/TIF 模板，替换智能对象中的图片和 `tag` 文字图层，并输出 JPG 文件。

## 文件说明

| 文件 | 说明 |
| --- | --- |
| `ps-auto-runner.ps1` | 主程序，双击或用 PowerShell 运行 |
| `ps-auto-config.json` | 配置保存文件，首次保存配置后自动生成 |
| `ps-auto-log.txt` | 程序运行日志，自动生成 |
| `ps-auto-last-run.log` | Photoshop 单轮处理日志，生成在输出文件夹C中 |

## 运行环境

- Windows 系统
- 已安装 Adobe Photoshop
- PowerShell
- Photoshop 模板文件格式支持：`.psd`、`.tif`、`.tiff`
- 输入图片格式支持：`.jpg`、`.png`

## 启动方式

在当前目录中找到：

```text
ps-auto-runner.ps1
```

右键选择：

```text
使用 PowerShell 运行
```

如果系统阻止脚本运行，可以打开 PowerShell，执行：

```powershell
powershell -ExecutionPolicy Bypass -File "d:\360MoveData\Users\Administrator\Desktop\ps\ps-auto-runner.ps1"
```

## 界面配置

程序启动后，需要配置以下 4 个路径：

### 文件夹A：非定制单子-片图输入文件夹

这里放每个货号对应的图片文件夹。

示例：

```text
文件夹A
├─ ABC123-红色
│  ├─ 01.jpg
│  ├─ 02.jpg
│  └─ 03.png
├─ DEF456-蓝色
│  ├─ 01.jpg
│  └─ 02.png
```

其中：

- 子文件夹名就是“货号”
- `-` 前面的内容就是“款号”

例如：

```text
ABC123-红色
```

对应：

```text
货号 = ABC123-红色
款号 = ABC123
```

### 文件夹B：工厂刀图_样机

这里放每个款号对应的 PSD/TIF 模板文件夹。

示例：

```text
文件夹B
├─ ABC123
│  ├─ 正面.psd
│  ├─ 背面.psd
│  └─ 侧面.tif
├─ DEF456
│  ├─ 模板1.psd
│  └─ 模板2.tif
```

程序会根据“款号”自动进入对应的模板文件夹。

### 文件夹C：非定制单子-刀图输出文件夹

这里是 JPG 输出目录。

程序会自动按货号创建子文件夹。

示例输出：

```text
文件夹C
├─ ABC123-红色
│  ├─ ABC123-红色-正面.jpg
│  ├─ ABC123-红色-背面.jpg
│  └─ ABC123-红色-侧面.jpg
```

### Ps 的安装路径

请选择 Photoshop 的 `Photoshop.exe`。

常见路径示例：

```text
C:\Program Files\Adobe\Adobe Photoshop 2024\Photoshop.exe
```

如果路径外面带双引号，程序会自动去掉。

## 按钮说明

| 按钮 | 作用 |
| --- | --- |
| 保存配置 | 保存当前填写的路径，下次打开自动读取 |
| 立即执行一次 | 马上执行一轮批处理 |
| 开始每3分钟执行 | 启动定时任务，每 3 分钟执行一次，并立即执行一轮 |
| 停止定时 | 停止定时任务 |

## Photoshop 模板要求

每个 PSD/TIF 模板中，需要有智能对象图层，图层名满足：

- 包含 `Layers`
- 不包含 `拷贝`
- 图层名中能提取到两位数字

示例图层名：

```text
Layers 01
Layers 02
Layers03
```

程序会删除图层名中的空格，然后取最后两位数字。

例如：

| 图层名 | 提取到的编号 |
| --- | --- |
| `Layers 01` | `01` |
| `Layers02` | `02` |
| `前片 Layers 03` | `03` |

然后程序会在当前货号文件夹中查找：

```text
01.jpg
```

如果没有，再查找：

```text
01.png
```

## 智能对象内部要求

打开智能对象后，程序会处理：

1. 查找名字包含 `Layers` 的图片图层
2. 用对应的 JPG/PNG 图片替换它
3. 查找名字为 `tag` 的文字图层
4. 把 `tag` 文字内容替换为当前货号
5. 保存并关闭智能对象

## 输出规则

程序不会修改模板原文件。

每个模板处理完成后，会另存为 JPG：

```text
文件夹C\货号\货号-模板文件名.jpg
```

例如：

```text
文件夹C\ABC123-红色\ABC123-红色-正面.jpg
```

## 处理流程

程序执行逻辑如下：

1. 循环文件夹A中的所有子文件夹
2. 当前子文件夹名作为“货号”
3. 截取货号中 `-` 前面的字符作为“款号”
4. 根据 `文件夹B\款号` 找到模板文件夹
5. 循环模板文件夹内所有 `.psd`、`.tif`、`.tiff` 文件
6. 用 Photoshop 打开模板
7. 循环模板中的所有图层
8. 找到包含 `Layers` 且不包含 `拷贝` 的图层
9. 从图层名提取两位编号
10. 在当前货号文件夹中查找对应编号的 `.jpg` 或 `.png`
11. 编辑智能对象并替换图片、替换 `tag` 文字
12. 保存智能对象
13. 把模板另存为 JPG 到文件夹C
14. 继续处理下一个模板、下一个货号

## 日志查看

程序窗口下方会显示实时日志。

同时会生成日志文件：

```text
ps-auto-log.txt
```

每一轮 Photoshop 内部处理结果会写到输出文件夹C中的：

```text
ps-auto-last-run.log
```

如果有模板文件夹找不到、图片编号找不到、处理失败等情况，会写入日志。

## 注意事项

1. 运行前请先关闭不需要保存的 Photoshop 文档，避免误操作。
2. 模板图层命名必须包含 `Layers`，并且编号要能对应到输入图片。
3. 智能对象内部的文字图层名称必须是 `tag`。
4. 输入图片命名必须是两位编号，例如 `01.jpg`、`02.png`。
5. 程序不会改变 Photoshop 文档的分辨率、厘米尺寸和色彩模式。
6. 如果一轮任务还没执行完，下一轮定时会自动跳过，避免重复处理。
7. 输出文件如果已存在，Photoshop 另存时可能会覆盖同名 JPG。

## 常见问题

### 1. 点击运行后窗口一闪而过

可能是系统禁止运行 PowerShell 脚本。请使用下面命令启动：

```powershell
powershell -ExecutionPolicy Bypass -File "d:\360MoveData\Users\Administrator\Desktop\ps\ps-auto-runner.ps1"
```

### 2. 提示 Ps 安装路径不存在

请点击“浏览”，选择真实存在的 `Photoshop.exe` 文件。

### 3. 提示找不到款号文件夹

请检查：

- 文件夹A中的货号文件夹是否包含 `-`
- `-` 前面的款号是否和文件夹B中的款号文件夹名称一致

例如：

```text
货号文件夹：ABC123-红色
模板文件夹：文件夹B\ABC123
```

### 4. 提示找不到图片

请检查当前货号文件夹中是否存在对应编号图片。

例如图层名是：

```text
Layers 01
```

则图片应为：

```text
01.jpg
```

或：

```text
01.png
```

### 5. tag 没有替换

请确认智能对象内部文字图层名称是：

```text
tag
```

大小写不敏感，但最好统一使用小写 `tag`。
