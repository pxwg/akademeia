# Akademeia 卡片

卡片存在 `notes/` 中。用支持 `exrc` 的 Neovim 从仓库打开，启用 `:set exrc` 并用 `:trust` 信任根目录的 `.nvim.lua`。重新打开后，局部配置会通过当前 opam switch 启动 Ospero LSP。

首次检出时初始化依赖。LSP 使用 Dune 3.24、Yojson 和 URI。网页预览还需要 Typst 和 Node.js，MathJax 依赖由本地和 CI 共用的 npm 锁文件固定。

```sh
git submodule update --init
opam install 'dune>=3.24' yojson uri
npm ci --prefix .ospero/reader
opam exec -- dune build --root .ospero ./card_lsp.exe ./card_preview.exe
```

生成离线单文件网页预览（默认输出到根目录 `index.html`，带 `--open` 自动在浏览器打开）：

```sh
./.ospero/preview --open
```

发布时，在仓库的 **Settings → Pages → Source** 选择 **GitHub Actions**。推送到 `main` 后，workflow 会从源文件生成并部署 `_site/index.html`。也可以在 **Actions → Publish to GitHub Pages** 手动运行。

阅读器内嵌思源宋体 WOFF2 子集，覆盖 GB 2312 一级汉字、生成子集时站内出现的汉字和中文标点。新增生僻字时，先生成当前预览，再用带 Brotli 支持的 FontTools 和 [Adobe 思源宋体 2.003R 的简体中文可变字体](https://raw.githubusercontent.com/adobe-fonts/source-han-serif/2.003R/Variable/TTF/Subset/SourceHanSerifCN-VF.ttf) 更新子集，最后重新构建页面。

```sh
./.ospero/preview
python .ospero/reader/fonts/subset_han_serif.py /path/to/SourceHanSerifCN-VF.ttf index.html
./.ospero/preview
```

字体按 [SIL OFL 1.1](reader/fonts/source-han-serif-OFL.txt) 分发。

| 键位 | 操作 |
| --- | --- |
| `<leader>zn` | 输入文件名和标题，创建并打开 Typst 卡片。文件名去掉可选的 `.typ` 后缀后用作 ID，留空才生成时间戳 |
| `<leader>zf` | 按标题或 ID 查找并跳转到卡片，支持嵌套卡片 |
| `<leader>zp` | 构建离线 HTML 阅读页并在浏览器中打开预览 |
| `<leader>zd` | 确认后删除当前根卡片的文件。存在跨文件引用或未保存修改时停止 |
| `<leader>oz` | 将当前子标题注册为卡片，添加 `///` 和第一个可用的 `<父ID:i>` |

卡片由标题前紧邻的 `///` 和标题末尾的 `<id>` 声明。空的 `///` 使用默认元数据。唯一可编辑的字段是 `tags`，接受 `physics` 和 `math`，可选一个或两个。普通小节无需声明。可以使用更深一级的卡片标题声明嵌套卡片。子卡片省略 `tags` 时继承父卡片的有效标签。显式写 `tags` 会使用本卡片的值，包括 `tags = []`。标签逐层传递，直到下一处显式声明。

```typst
/// tags = ["physics", "math"]
= 配分函数 <partition-function>
```

新卡片把输入的标题直接写成 Typst 标记。模板开头导入 `/.ospero/card.typ` 并 `#show: card-source`，随后是元数据与卡片标题。新卡片预填 `/// tags = []`，光标停在 `]` 上，按 `i` 即可进入数组补全标签。单卡编译时使用 `typst compile --root . notes/<id>.typ`，让跨卡片引用在独立文档中有可读的显示。

在卡片中连续输入 `@@` 会展开为 `@zk:`，可以接着输入 ID 或使用 LSP 补全。

使用 `@zk:id` 引用卡片，例如 `@zk:partition-function` 或 `@zk:partition-function[配分函数]`。嵌套卡片沿用它的完整 ID，例如 `@zk:partition-function:1`。空目标 `@zk:` 和找不到的卡片 ID 会收到 Ospero 诊断。普通 `@id` 仍使用 Typst 自带的引用和引文语法。

在元数据或输入 `@zk:` 后使用 LSP 补全。卡片标题、ID、引用、元数据字段和标签值会获得语义高亮。对卡片引用，Neovim 的 `K`、`grd` 和 `grr` 分别显示标题与标签、跳到定义和查找引用。Neovim 把可解析的引用显示成 `[标题]` 或 `[自定义文字]`。光标进入引用内部时显示源码，同一行上的其他引用仍保留标题显示。
