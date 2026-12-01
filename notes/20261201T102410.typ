#import "/.ospero/card.typ": card-source
#show: card-source

/// tags = ["math"]
= 黎曼积分 <20261201T102410>

设 $f$ 是定义在闭区间 $[a,b]$ 上的有界实函数，且 $a < b$。把区间分割为 $a = x_0 < x_1 < dots < x_n = b$，在每个小区间 $[x_(i-1), x_i]$ 中选一点 $xi_i$，用该点的函数值乘以小区间的长度，再求和。所得的和称为*黎曼和*
$
  sum_(i=1)^n f(xi_i) (x_i - x_(i-1)).
$

///
== 黎曼可积 <20261201T102410:1>

若最宽的小区间的长度趋于零时，无论怎样分割和取样，黎曼和都趋于同一个数，就称 $f$ 在 $[a,b]$ 上*黎曼可积*。这个极限称为 $f$ 在 $[a,b]$ 上的*黎曼积分*，记作 $integral_a^b f(x) dif x$。

闭区间上的连续函数黎曼可积。
/// end

定积分带有方向。约定 $integral_a^a f(x) dif x = 0$，并在上下限互换时取相反数
$
  integral_b^a f(x) dif x = - integral_a^b f(x) dif x.
$
若 $f$ 在 $[a,b]$ 上可积，且 $a < c < b$，则可以沿 $c$ 将积分分成两段再相加
$
  integral_a^b f(x) dif x = integral_a^c f(x) dif x + integral_c^b f(x) dif x.
$
