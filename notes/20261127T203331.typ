#import "/.ospero/card.typ": card-source, include-note
#show: card-source

/// tags = ["math"]
= 矢量的坐标分解 <20261127T195124:1>

设 $V$ 是 $n$ 维@zk:20261127T195124:0，选定一组有序基 $(e_1, dots, e_n)$，其中每个 $e_i$ 称为基矢。每个矢量 $v in V$ 都能唯一地写成
$
  v = sum_(i=1)^n v^i e_i.
$
系数 $(v^1, dots, v^n)$ 就是 $v in V$ 在这组基下的坐标。例如，平面上的位移 $2 e_1 + e_2$ 在基 $(e_1, e_2)$ 下的坐标是 $(2, 1)$。

若空间带有@zk:20261128T211523[]，并且基矢两两垂直，就可以用@zk:20261127T195124:1:2[]直接求出各个分量。

///
== 正交投影 <20261127T195124:1:2>

通常这就是我们所说的“投影”——因为正交是一个非常利于作图的性质。

在平面上，把 $v$ 的起点放在原点，从它的终点向一条过原点的直线作垂线。从原点指向垂足的矢量，就是 $v$ 在这条直线上的*正交投影*。

在带有@zk:20261128T211523[]的空间中，设非零矢量 $e$ 张成直线 $L$。$v$ 在 $L$ 上的正交投影是唯一满足 $v - p$ 与 $e$ 正交的矢量 $p in L$。写成 $p = c e$，由 $chevron.l v - c e, e chevron.r = 0$ 得到
$
  p = frac(chevron.l v\, e chevron.r, chevron.l e\, e chevron.r) e.
$

///
== 矢量的正交分解 <20261127T195124:1:1>

设 $V$ 带有内积 $chevron.l dot.c, dot.c chevron.r$，基矢 $e_1, dots, e_n$ 两两正交。将 $v$ 的坐标分解与 $e_i$ 取内积，只有沿 $e_i$ 的一项留下，因此
$
  v^i = frac(chevron.l v\, e_i chevron.r, chevron.l e_i\, e_i chevron.r).
$
其中 $v^i e_i$ 是 $v$ 在 $e_i$ 所在直线上的正交投影。这些投影相加得到 $v$，称为 $v$ 的*正交分解*。

///
=== 单位正交基 <20261127T195124:1:1:1>

如果一组基的基矢两两正交，长度都为 $1$，就称它为*单位正交基*。此时分母 $chevron.l e_i, e_i chevron.r = 1$，所以坐标可以直接由内积读出：
$
  v^i = chevron.l v, e_i chevron.r.
$
