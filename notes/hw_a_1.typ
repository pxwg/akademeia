#import "/.ospero/card.typ": card-source, include-note
#show: card-source

/// tags = ["math"]
= 换元积分法习题 <hw_a_1>

用@zk:20261201T102412[换元积分法]计算下列各题。@zk:20261201T102409[不定积分]请注明适用区间，并通过求导检验结果；定积分请写出换元后的积分上下限。

+ $
    integral 2 x sin(x^2) dif x.
  $

+ $
    integral (ln x)/(x (1 + (ln x)^2)^2) dif x.
  $

+ $
    integral_0^2 x/sqrt(5 - 2 x) dif x.
  $

+ $
    integral_0^(sqrt(2)) frac(x^2, sqrt(4 - x^2)) dif x.
  $
  提示：可用@zk:20261201T102412:1[三角换元]。

+ $
    integral_0^(pi/2) 1/(2 + sin x) dif x.
  $
  提示：用@zk:20261201T102412:2[正切半角换元] $t = tan(x/2)$，把被积式化为有理式。

+ $
    integral_0^2 frac(x^2, sqrt(4 + x^2)) dif x.
  $
  提示：用@zk:20261201T102412:3[双曲换元] 计算。

+ $
    integral_0^3 (abs(2 x - 2) (1 + (x - 1)^2))/(1 + (x - 1)^4) dif x.
  $
  令 $u = (x - 1)^2$，用@zk:20261201T102410[定积分的区间可加性]在 $x = 1$ 处分段换元，并解释两段积分的上下限与符号如何确定。
