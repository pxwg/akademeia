#import "/.ospero/card.typ": card-source, include-note
#show: card-source

/// tags = ["physics"]
= @zk:20261127T194151:3[]中的参考系变换 <20261127T215152>

同一个质点的位矢、速度和加速度，在两个相对运动的@zk:20261127T194151:2[参考系]中如何联系起来？我们从两个原点和质点的位置关系出发，再来考察速度和加速度。

///
== 位置的参考系变换 <20261127T215152:1>

#include-note([@zk:20261127T221330])

设 $P$ 是所考察的@zk:20261127T194441[质点]。从 $O$ 指向 $P$，可以先从 $O$ 指向 $O'$，再从 $O'$ 指向 $P$。因此，$P$ 在 $S$ 系中的@zk:20261127T194151:1[位矢]为
$
  bold(x) = bold(R) + bold(x)'.
$
利用@zk:20261127T195124:1[坐标分解]，上述表达式可以写成：
$
  x^(i) bold(e)_(i) = bold(R) + (x')^(i) bold(e)'_(i),
$
其中 $x^(i)$ 和 $(x')^(i)$ 是所考察质点在 $S$ 和 $S'$ 系之中的@zk:20261127T194151:4[坐标]。

///
== 速度的参考系变换 <20261127T215152:2>

#include-note([@zk:20261127T221330])

我们来考察分别在 $S$ 系和 $S'$ 系中测得的质点速度之间的关系。由@zk:20261127T215152:1[位置关系]，我们有：
$
  x^(i) bold(e)_(i) = bold(R) + (x')^(i) bold(e)'_(i).
$
两个参考系中的速度分别由各自测得的坐标对时间求导得到，因此：
$
  bold(v) = dot(x^(i)) bold(e)_(i), quad bold(v)' = dot((x')^(i)) bold(e)'_(i).
$
在 $S$ 系中对@zk:20261127T215152:1[位置关系]求导 (此时 $bold(e)_(i)$ 不随时间变化)，利用@zk:20261127T220144[莱布尼兹律]，我们有：
$
  bold(v) = bold(V)_(O') + (v')^(i) bold(e)'_(i) + (x')^(i) dot(bold(e)')_(i),
$
其中 $bold(V)_(O') = dot(bold(R))$ 是 $S'$ 系原点在 $S$ 系中的速度。利用@zk:20261127T220622[单位向量求导法则]，我们有：
$
  dot(bold(e)')_(i) = bold(omega)_(S,S') times bold(e)'_(i),
$
因此得到：
$
  bold(v) = bold(V)_(O') + bold(v)' + bold(omega)_(S,S') times bold(x)'.
$
如果质点在 $S'$ 系中静止 (即 $bold(v)' = 0$)，它在 $S$ 系中的速度就是 $bold(V)_(O') + bold(omega)_(S,S') times bold(x)'$。这就是质点在该处的*牵连速度*。

///
== 加速度的参考系变换 <20261127T215152:3>

#include-note([@zk:20261127T221330])

我们来考察两个参考系中测得的加速度之间的关系。先写下@zk:20261127T215152:2[速度关系]：
$
  bold(v) = bold(V)_(O') + bold(v)' + bold(omega)_(S,S') times bold(x)'.
$
在 $S$ 系中求导，左边得到 $bold(a)$，右边第一项得到 $bold(A)_(O')$。对 $bold(v)' = (v')^(i) bold(e)'_(i)$ 求导时，分量的变化给出 $bold(a)'$，基矢的变化则由@zk:20261127T220622[单位向量求导法则]给出：
$
  dot(bold(v)') & = dot((v')^(i)) bold(e)'_(i) + (v')^(i) dot(bold(e)')_(i) \
                & = bold(a)' + bold(omega)_(S,S') times bold(v)',
$
同样，在 $S$ 系中对 $bold(x)' = (x')^(i) bold(e)'_(i)$ 求导，有：
$
  dot(bold(x)') = bold(v)' + bold(omega)_(S,S') times bold(x)'.
$
于是，对速度关系的最后一项使用@zk:20261127T220144[莱布尼兹律]，我们有：
$
  dot(bold(omega))_(S,S') times bold(x)' + bold(omega)_(S,S') times dot(bold(x)')
  &= bold(beta)_(S,S') times bold(x)' + bold(omega)_(S,S') times bold(v)' \
  & quad + bold(omega)_(S,S') times (bold(omega)_(S,S') times bold(x)'),
$

我们可以看到，$bold(omega)_(S,S') times bold(v)'$ 出现了两次：一次来自 $bold(v)'$ 所用的基矢在转动，另一次来自对牵连速度中的转动项求导。合并各项，我们得到：
$
  bold(a) &= bold(A)_(O') + bold(a)' + 2 bold(omega)_(S,S') times bold(v)' \
  &quad + bold(beta)_(S,S') times bold(x)' + bold(omega)_(S,S') times (bold(omega)_(S,S') times bold(x)').
$
其中 $2 bold(omega)_(S,S') times bold(v)'$ 被称为*科里奥利加速度*。如果质点在 $S'$ 系中保持静止，那么 $bold(v)'$ 和 $bold(a)'$ 均为零，余下三项之和就是质点在该处的*牵连加速度*。
