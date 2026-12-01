#import "/.ospero/card.typ": card-source
#show: card-source

/// tags = ["math"]
= 莱布尼兹记号 <20261201T101810>

当 $y = f(x)$ 时，导数 $f'(x)$ 也可以写成 $frac(dif y, dif x)$。这是导数的*莱布尼兹记号*，分子写因变量 $y$ 的微分，分母写自变量 $x$ 的微分。

微分 $dif y$ 给出 $y$ 的变化量关于 $dif x$ 的线性部分。具体地，在 $f$ 可导处，取 $dif x = Delta x$，则
$
  dif y = f'(x) dif x, quad Delta y = dif y + o(Delta x).
$
这里用@zk:20261201T102124:2[]表示余项与 $Delta x$ 的比值趋于零。若 $f$ 在 $x$ 附近@zk:20261201T102302[二阶连续可导]，余项可以用@zk:20261201T102124:1[]写成 $cal(O)((Delta x)^2)$。

在@zk:20261201T101809[]的设定下，如果 $y$ 通过 $u$ 依赖于 $x$，$frac(dif y, dif u)$ 表示把 $u$ 作为自变量求导。
