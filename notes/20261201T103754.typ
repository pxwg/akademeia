#import "/.ospero/card.typ": card-source
#show: card-source

/// tags = ["math"]
= 欧拉公式 <20261201T103754>

对实数 $theta$，*欧拉公式*把复指数写成已知的余弦与正弦
$ e^(i theta) = cos theta + i sin theta, quad i^2 = -1. $
在复平面上，右边表示单位圆上与正实轴夹角为 $theta$ 的点。

若从指数的幂级数展开出发，将 $z = i theta$ 代入 $e^z = sum_(n=0)^infinity z^n/n!$，偶次项之和是 $cos theta$，奇次项之和是 $i sin theta$。

由指数的乘法法则，$e^(x + i theta) = e^x (cos theta + i sin theta)$。特别地，把 $theta$ 与 $-theta$ 对应的两式相加或相减，得到
$
  cos theta = (e^(i theta) + e^(-i theta))/2, quad sin theta = (e^(i theta) - e^(-i theta))/(2 i).
$
指数的这两种组合也出现在@zk:20261201T103755[]的定义中。
