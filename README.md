# 随身工具（iOS）

SwiftUI 单 target 工程，五个功能全部本地运行、不联网：

- **视频转 GIF**：相册选视频、拖选截取区间、调帧率与宽度，ImageIO 直出 GIF，可分享或存相册
- **图片转 PDF**：多选照片合成 PDF，逐页排序、旋转 / 翻转校正、A4 竖横或原图比例、边距与压缩质量可调，PDFKit 预览，支持重命名、分享、存到「文件」
- **证件扫描**：拍照或相册导入，Vision 自动找纸张四角 + CoreImage 透视拉正；四档滤镜（原图 / 增强 / 灰度 / 黑白）配六项微调（亮度 / 对比度 / 去阴影 / 纸白 / 锐化 / 饱和度）、左右旋转与翻转、批量套用、调页序，一键导出 PDF 并可重命名。像素处理走 `ToolBox/ScanCore.c`（纯 C，纸张曲线 / 阴影均值 / 纸面提白 / 亮度锐化 / Bradley 自适应二值），Swift 只做管线与界面
- **Python 速查**：离线语法手册（基础 / 字符串 / 容器 / 函数与类 / 文件异常 / 标准库 / 常用片段），可搜索、可一键复制；另有「我的片段」可新建、编辑、删除，本地保存
- **节日日历**：公历 + 农历节日（农历用 Foundation `Calendar(identifier: .chinese)` 推算，无第三方库）

> 本项目**不含蓝牙 / Wi‑Fi 功能**，也**不含自签 / 签名助手**相关代码。

## 构建

CI（GitHub Actions，macOS runner）自动执行：

```bash
brew install xcodegen
xcodegen generate
xcodebuild -project ToolBox.xcodeproj -scheme ToolBox -configuration Release -sdk iphoneos \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" build
```

产物 `ToolBox.ipa` 上传到 Actions artifacts，并挂到 Release `latest`。

Bundle ID：`com.ouerjia.toolbox`　最低系统：iOS 17　App 名：随身工具

## 关于安装

这是**未签名 ipa**。iPhone 直接安装未签名包不可行，需要自备证书重签（p12 + 描述文件），或用 Mac + Xcode 直签。
