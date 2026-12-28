# 随身工具（iOS）

SwiftUI 单 target 工程，四个功能全部本地运行、不联网：

- **视频转 GIF**：相册选视频、拖选截取区间、调帧率与宽度，ImageIO 直出 GIF，可分享或存相册
- **图片转 PDF**：多选照片合成 PDF，逐页排序、旋转 / 翻转校正、A4 竖横或原图比例、边距与压缩质量可调，PDFKit 预览，支持重命名、分享、存到「文件」
- **文档扫描**：编辑界面和像素处理**不写 SwiftUI**，整块是 `ToolBox/Scanner.html` 里的原生 HTML + CSS + Canvas 2D + JS，用 WKWebView 加载。列表页顶部是虚线加图框（点一下弹中文「拍照 / 从相册选择」，选完即入库），进入某页的编辑界面后底部固定一条「导出 PDF」；编辑区拖四角校正透视（单应变换）、四档滤镜（原图 / 增强 / 灰度 / 黑白）、六项微调（亮度 / 对比度 / 去阴影 / 纸白 / 锐化 / 饱和度）、旋转与翻转、批量套用、页序与删除、重命名；选好的页会经 `ScanStore` 存进沙盒（`Documents/scan/`，原图压到 1800 px 的 JPEG + 参数清单），下次进来自动带回、可继续改或单页删，设置页可一键清缓存；导出时每页 JPEG 交给 Swift 的 `PdfMaker` 出 PDF，再预览 / 分享 / 存到「文件」
- **节日日历**：公历 + 农历节日（农历用 Foundation `Calendar(identifier: .chinese)` 推算，无第三方库）。农历节日先按农历年换算，再用公历年份过滤，腊月 / 正月不会串到别的年份；「最近节日」合并两年后去重排序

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

## 本地自测（没有 Xcode 也能跑）

```bash
npm i jsdom            # 只装一次
node tests/scanner.pixel.test.js   # 像素内核：滤镜 / 微调 / 单应变换
node tests/scanner.dom.test.js     # DOM 交互：加图、切滤镜、滑杆、四角、批量、导出、页库存档与还原
```

`scanner.dom.test.js` 把 `Scanner.html` 载进 jsdom（用替身 canvas / Image / WebKit 桥），真实派发 click / input / pointer 事件，验证每个按钮都有响应，并抓取导出消息。

## 关于安装

这是**未签名 ipa**。iPhone 直接安装未签名包不可行，需要自备证书重签（p12 + 描述文件），或用 Mac + Xcode 直签。
