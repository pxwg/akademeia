#import "/.ospero/card.typ": card-source
#show: card-source

/// tags = ["math"]
= 复合函数 <20261201T101809>

设 $g : X -> Y$，$f : Y -> Z$。先对 $x in X$ 应用 $g$，再把所得的 $g(x)$ 作为 $f$ 的输入，便得到从 $X$ 到 $Z$ 的*复合函数* $f compose g$，其值为
$
  (f compose g)(x) = f(g(x)).
$
在这个复合中，$g$ 是内层函数，$f$ 是外层函数。

对实函数，复合式 $f(g(x))$ 有定义的条件是 $x$ 在 $g$ 的定义域内，且 $g(x)$ 在 $f$ 的定义域内。例如，取 $g(x) = x^2 - 1$、$f(u) = ln u$，则复合式 $ln(x^2 - 1)$ 的定义域由 $x^2 - 1 > 0$ 确定，即 $abs(x) > 1$。
