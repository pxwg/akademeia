#import "/.ospero/card.typ": card-source
#show: card-source

/// tags = ["math"]
= 链式法则 <20261201T101602>

设 $u = g(x)$，$y = f(u)$。若 $g$ 在 $x$ 处可导，$f$ 在 $g(x)$ 处可导，则@zk:20261201T101809[] $f(g(x))$ 在 $x$ 处可导，并满足*链式法则*
$
  (f(g(x)))' = f'(g(x)) g'(x).
$
其中 $f'(g(x))$ 是先对外层函数 $f$ 求导，再把内层函数的值 $g(x)$ 代入。用@zk:20261201T101810[]，同一条法则可以写成
$
  frac(dif y, dif x) = frac(dif y, dif u) frac(dif u, dif x).
$
也可以先写 $dif u = g'(x) dif x$，再代入 $dif y = f'(u) dif u$，得到 $dif y = f'(g(x)) g'(x) dif x$。

例如，求 $y = sqrt(1 + x^2)$ 的导数。令 $u = 1 + x^2$，则 $y = sqrt(u)$，所以
$
  frac(dif y, dif x) = frac(1, 2 sqrt(u)) dot 2 x = frac(x, sqrt(1 + x^2)).
$
