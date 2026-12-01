#import "/.ospero/card.typ": card-source
#show: card-source

/// tags = ["math"]
= 双曲函数 <20261201T103755>

对实数 $t$，定义*双曲余弦* $cosh t$ 和*双曲正弦* $sinh t$
$ cosh t = (e^t + e^(-t))/2, quad sinh t = (e^t - e^(-t))/2. $
两式相加得 $e^t$，相减得 $e^(-t)$。因此 $(cosh t + sinh t)(cosh t - sinh t) = 1$，即
$ cosh^2 t - sinh^2 t = 1. $
又因为 $cosh t > 0$，点 $(cosh t, sinh t)$ 位于双曲线 $X^2 - Y^2 = 1$ 的右支。这与三角函数形成对照，其中，$(cos t, sin t)$ 位于单位圆 $X^2 + Y^2 = 1$ 上。

用@zk:20261201T101602[]对指数定义求导，得到
$ (cosh t)' = sinh t, quad (sinh t)' = cosh t. $
所以 $sinh t$ 严格递增，由指数定义也可看出它的值域是 $RR$。

现在我们来考虑复变量的情况，即，将 $t$ 与 $-t$ 换成 $i theta$ 与 $-i theta$，并用上面的指数式来定义复数自变量下的双曲函数，由@zk:20261201T103754[]可得
$ cosh(i theta) = cos theta, quad sinh(i theta) = i sin theta. $
