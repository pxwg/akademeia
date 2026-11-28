#import "/.ospero/card.typ": card-source, include-note
#show: card-source

/// tags = ["math"]
= 内积 <20261128T211523>

内积让我们用矢量本身定义长度，也能判断两个矢量是否垂直。

设 $V$ 是 $RR$ 上的@zk:20261127T195124:0[]。$V$ 上的*内积*是一个映射 $V times V -> RR$，记为 $chevron.l u, v chevron.r$，它满足以下条件。

- 双线性：对每个变量分别线性。
- 对称性：$chevron.l u, v chevron.r = chevron.l v, u chevron.r$。
- 正定性：若 $v != 0$，则 $chevron.l v, v chevron.r > 0$。

由内积定义矢量的长度 $norm(v) = sqrt(chevron.l v\, v chevron.r)$。当 $chevron.l u, v chevron.r = 0$ 时，称 $u$ 和 $v$ *正交*。

///
== 标准内积 <20261128T211523:1>

在 $RR^n$ 中，标准内积为
$
  chevron.l u, v chevron.r = sum_(i=1)^n u_i v_i.
$
由它得到的距离 $norm(u - v)$ 就是@zk:20261128T194236:1[]。
