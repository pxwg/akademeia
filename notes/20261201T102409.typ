#import "/.ospero/card.typ": card-source
#show: card-source

/// tags = ["math"]
= 不定积分 <20261201T102409>

设 $f$ 定义在区间 $I$ 上。若 $F'(x) = f(x)$ 对 $I$ 上每一点成立，就称 $F$ 是 $f$ 在 $I$ 上的一个*原函数*。若 $F$ 和 $G$ 都是 $f$ 的原函数，则 $(F - G)' = 0$。由@zk:20261201T102759[中值定理]，$F - G$ 在 $I$ 上是常数。

函数 $f$ 在 $I$ 上的全体原函数称为 $f$ 的*不定积分*。给定一个原函数 $F$，可写成
$
  integral f(x) dif x = F(x) + C, quad C in RR.
$
计算后，可以对 $F$ 求导来检验结果。
