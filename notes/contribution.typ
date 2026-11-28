#import "/.ospero/card.typ": card-source, include-note
#show: card-source

/// tags = []
= 贡献指南 <contribution>

///
== 最快的方式是提出 Issue！ <contribution:1>

@zk:home 是开源的！受限于作者水平，遇到知识正确性问题、表述错误或者单纯只是有错别字，欢迎你以 #link("https://github.com/pxwg/akademeia/issues")[GitHub Issue] 的形式联系开发者。

=== 想要修改？

本项目通过拉取请求 (Pull Request) 接收修改。请先用 Issue 说明你想解决的问题。如果已经有相关 Issue，可以直接沿用。

如果要新建或修改笔记，请参考@zk:contribution:2:1[]。完成修改后，请提交拉取请求，在说明中链接对应的 Issue，并简要说明修改。

///
== 项目概览 <contribution:2>

实验性的物理竞赛理论考试导向 Zettelkasten 知识库，基于 #link("https://github.com/pxwg/ospero")[Ospero] 开发。`.ospero` 中包含一个语言服务器、一个局部 Neovim 配置。

///
=== 卡片规范 <contribution:2:1>

从一个概念开始，保持每个卡片内容专注于这个概念本身而不发散。下面是@zk:20261127T201647[]卡片的简化样例，可以照这个格式在 `notes/` 下新建一个 `.typ` 文件。

```typst
#import "/.ospero/card.typ": card-source
#show: card-source

/// tags = ["math"]
= 邻域 <20261127T201647>

在带有@zk:20261128T194236[]的空间 $(X, d)$ 中，若集合 $U$ 包含某个
以 $p$ 为中心、半径 $r > 0$ 的开球，则称 $U$ 是 $p$ 的邻域。
```

`///` 紧贴标题上一行，用来声明卡片并设置标签。标题末尾的 `<...>` 是卡片 ID。新建卡片时，请使用一个新的 ID，并以该 ID 作为文件名。

*让卡片与已有概念深度、强烈链接。* 写到定义依赖的概念，或用到已有的结论时，请在正文中链接相应的卡片。上例把“度量”卡放在定义用到它的地方，读者可以顺着链接查到距离是怎样定义的。`@zk:id[]` 默认以目标卡片的标题作为显示文字，需要别名时才写 `@zk:id[别名]`。

在仓库根目录运行 `typst compile --root . notes/20261127T201647.typ` 可以预览现有的「邻域」卡片。预览自己写的卡片时，把路径换成新文件的路径。单独编译时，如果文档里没有目标卡片，未指定别名的引用会显示目标 ID。

///
== AI Policy <contribution:3>

我们鼓励读者在学习时使用 AI 工具，帮助理解概念并查找不同概念之间的关联，进而降低学习门槛。构建 @zk:home 的一个动机，就是为借助 AI 学习的读者提供可参考的内容和知识关联。

未经人工审核的 Issue、评论、拉取请求 (Pull Request) 和提交 (Commit) 会增加维护者核实和审阅的负担。如果你让 AI 在本项目的源码托管平台上代表你采取行动，请先亲自审核相关内容，并确认在同样的情境下，你自己也会选择采取同样的行动。你对 AI 代表你发布的内容和采取的行动负有与亲自发布或行动时同等的责任。
