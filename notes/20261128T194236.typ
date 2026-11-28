#import "/.ospero/card.typ": card-source, include-note
#show: card-source

/// tags = ["math"]
= 度量 <20261128T194236>

直观上，*度量*给出任意两点之间的距离。

设 $X$ 是一个集合。若函数 $d: X times X -> RR$ 对任意 $x, y, z in X$ 满足以下条件，则称 $d$ 是 $X$ 上的度量，称 $(X, d)$ 为*度量空间*。

- 非负性与同一性：$d(x, y) >= 0$，且 $d(x, y) = 0$ 当且仅当 $x = y$。
- 对称性：$d(x, y) = d(y, x)$。
- 三角不等式：$d(x, z) <= d(x, y) + d(y, z)$。从 $x$ 到 $z$ 的距离至多等于经由 $y$ 的两段距离之和。

///
== 欧氏度量 <20261128T194236:1>

在 $RR^n$ 中，两点间的欧氏距离是从一点指向另一点的位移的长度。设两点的坐标分别为 $x = (x_1, dots, x_n)$ 和 $y = (y_1, dots, y_n)$，由勾股定理得到*欧氏度量*
$
  d(x, y) = sqrt(sum_(i=1)^n (x_i - y_i)^2).
$
