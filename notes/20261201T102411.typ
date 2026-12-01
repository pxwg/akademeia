#import "/.ospero/card.typ": card-source
#show: card-source

/// tags = ["math"]
= 微积分基本定理 <20261201T102411>

设 $f$ 在闭区间 $[a,b]$ 上连续。由连续性，$f$ 在 $[a,b]$ 上@zk:20261201T102410:1[黎曼可积]。定义变上限积分
$
  A(x) = integral_a^x f(t) dif t, quad x in [a,b].
$
则 $A$ 在 $[a,b]$ 上连续，且在 $(a,b)$ 上满足 $A'(x) = f(x)$。这是因为当 $h != 0$ 时，差商
$
  (A(x+h) - A(x))/h = 1/h integral_x^(x+h) f(t) dif t
$
是 $f$ 在 $x$ 和 $x+h$ 之间的平均值。由 $f$ 在 $x$ 处连续，这个平均值随 $h -> 0$ 趋于 $f(x)$。

如果 $F$ 在 $[a,b]$ 上连续，且是 $f$ 在 $(a,b)$ 上的一个@zk:20261201T102409[原函数]，那么
$
  integral_a^b f(x) dif x = F(b) - F(a).
$
因为 $F$ 和 $A$ 在 $(a,b)$ 上的导数相同，它们只差一个常数。由端点处的连续性以及 $A(a) = 0$，取两端的函数值之差就得到上式。
