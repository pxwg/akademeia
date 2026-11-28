#import "/.ospero/card.typ": card-source, include-note
#show: card-source

/// tags = ["math"]
= 邻域 <20261127T201647>

直观上，点 $p$ 的*邻域*是一个把 $p$ 连同它附近所有足够近的点都包含在内的集合。例如，数轴上的区间 $(-1, 2)$ 是 $0$ 的邻域，因为它包含 $0$ 两侧所有离 $0$ 不到 $1$ 的点。

设 $(X, d)$ 是一个@zk:20261128T194236[度量]空间，$p in X$。若存在 $r > 0$ 使得以 $p$ 为中心、半径为 $r$ 的开球
$
  B_r (p) = {x in X : d(x, p) < r}
$
包含在 $U subset.eq X$ 中，则称 $U$ 是 $p$ 的邻域。
