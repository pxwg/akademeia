#import "/.ospero/card.typ": card-source, include-note
#show: card-source

/// tags = ["math"]
= 欧氏空间单位向量求导法则 <20261127T220622>

考虑一个随三维坐标架一起转动的单位向量 $bold(E)$。设这个坐标架相对于@zk:20261127T194151:2[参考系] $S$ 的@zk:20261127T233858[角速度]为 $bold(Omega)$。在 $S$ 系中求导，我们有：
$
  dot(bold(E)) = bold(Omega) times bold(E).
$

这是因为 $bold(E)$ 在转动坐标架中的分量固定。若从时刻 $t$ 到 $t+h$ 的转动为 $I + h A + o(h)$，那么这个转动也把 $bold(E)(t)$ 送到 $bold(E)(t+h)$。因此 $dot(bold(E)) = A bold(E)$，而在三维，@zk:20261127T233858:2[角速度的矢量表示]给出 $A bold(E) = bold(Omega) times bold(E)$。
